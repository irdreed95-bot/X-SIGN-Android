const json = (body, status = 200) => new Response(JSON.stringify(body), {
  status, headers: { "content-type": "application/json; charset=utf-8", "cache-control": "no-store" }
});
const seconds = () => Math.floor(Date.now() / 1000);
const hex = (bytes) => [...new Uint8Array(bytes)].map(x => x.toString(16).padStart(2, "0")).join("");
async function digest(value) {
  return hex(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(value)));
}
function randomCode() {
  const bytes = crypto.getRandomValues(new Uint8Array(16));
  const raw = [...bytes].map(x => "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"[x % 32]).join("");
  return "XS-" + raw.match(/.{1,4}/g).join("-");
}
function admin(request, env) {
  const token = request.headers.get("authorization") || "";
  return !!env.ADMIN_TOKEN && token === `Bearer ${env.ADMIN_TOKEN}`;
}
async function body(request) {
  try { return await request.json(); } catch { return null; }
}
export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (request.method === "OPTIONS") return new Response(null, { status: 204, headers: {
      "access-control-allow-origin": "*",
      "access-control-allow-methods": "POST,GET,OPTIONS",
      "access-control-allow-headers": "content-type,authorization"
    }});
    if (url.pathname === "/health" && request.method === "GET") return json({ service: "xsign-subscriptions", status: "ok" });

    if (url.pathname === "/v1/catalog" && request.method === "GET") {
      const rows = await env.DB.prepare(`
        SELECT app_id, title, description, version, package_name
        FROM app_catalog WHERE enabled = 1 ORDER BY title COLLATE NOCASE
      `).all();
      return json({ apps: rows.results || [] });
    }

    if (url.pathname === "/v1/download" && request.method === "POST") {
      const data = await body(request);
      const code = typeof data?.code === "string" ? data.code.trim().toUpperCase() : "";
      const deviceId = typeof data?.deviceId === "string" ? data.deviceId.trim() : "";
      const appId = typeof data?.appId === "string" ? data.appId.trim() : "";
      if (!code || !deviceId || !appId) return json({ error: "invalid_request" }, 400);
      const now = seconds();
      const license = await env.DB.prepare(`
        SELECT expires_at, revoked_at, device_id FROM licenses WHERE code_hash = ?
      `).bind(await digest(code)).first();
      if (!license || license.revoked_at || license.device_id !== deviceId || !license.expires_at || license.expires_at <= now)
        return json({ error: "subscription_required" }, 403);
      const app = await env.DB.prepare(`
        SELECT title, package_name, apk_key FROM app_catalog
        WHERE app_id = ? AND enabled = 1
      `).bind(appId).first();
      if (!app) return json({ error: "app_not_found" }, 404);
      if (!env.APK_BUCKET) return json({ error: "private_apk_storage_not_configured" }, 503);
      const object = await env.APK_BUCKET.get(app.apk_key);
      if (!object) return json({ error: "apk_file_not_found" }, 404);
      return new Response(object.body, { status: 200, headers: {
        "content-type": "application/vnd.android.package-archive",
        "content-length": String(object.size),
        "content-disposition": 'attachment; filename="' + app.package_name.replace(/[^A-Za-z0-9._-]/g, "_") + '.apk"',
        "cache-control": "private, no-store"
      }});
    }

    if (url.pathname === "/v1/activate" && request.method === "POST") {
      const data = await body(request);
      const code = typeof data?.code === "string" ? data.code.trim().toUpperCase() : "";
      const deviceId = typeof data?.deviceId === "string" ? data.deviceId.trim() : "";
      if (!/^XS-(?:[A-HJ-NP-Z2-9]{4}-){3}[A-HJ-NP-Z2-9]{4}$/.test(code) || deviceId.length < 16 || deviceId.length > 128)
        return json({ error: "invalid_request" }, 400);
      const now = seconds();
      const hash = await digest(code);
      const update = await env.DB.prepare(`
        UPDATE licenses
        SET device_id = COALESCE(device_id, ?),
            activated_at = COALESCE(activated_at, ?),
            expires_at = COALESCE(expires_at, ? + duration_seconds)
        WHERE code_hash = ? AND revoked_at IS NULL
          AND (device_id IS NULL OR device_id = ?)
          AND (expires_at IS NULL OR expires_at > ?)
      `).bind(deviceId, now, now, hash, deviceId, now).run();
      const license = await env.DB.prepare(`
        SELECT plan, activated_at, expires_at, revoked_at, device_id
        FROM licenses WHERE code_hash = ?
      `).bind(hash).first();
      if (!license || license.revoked_at || license.device_id !== deviceId || !license.expires_at || license.expires_at <= now)
        return json({ error: "code_invalid_expired_or_in_use" }, 403);
      return json({ active: true, plan: license.plan, expiresAt: license.expires_at, serverTime: now });
    }

    if (url.pathname === "/v1/status" && request.method === "POST") {
      const data = await body(request);
      const code = typeof data?.code === "string" ? data.code.trim().toUpperCase() : "";
      const deviceId = typeof data?.deviceId === "string" ? data.deviceId.trim() : "";
      if (!code || !deviceId) return json({ error: "invalid_request" }, 400);
      const license = await env.DB.prepare(`
        SELECT plan, expires_at, revoked_at, device_id FROM licenses WHERE code_hash = ?
      `).bind(await digest(code)).first();
      const now = seconds();
      const active = !!license && !license.revoked_at && license.device_id === deviceId && license.expires_at > now;
      return json({ active, plan: active ? license.plan : null, expiresAt: active ? license.expires_at : null, serverTime: now });
    }

    if (url.pathname === "/admin/licenses" && request.method === "POST") {
      if (!admin(request, env)) return json({ error: "unauthorized" }, 401);
      const data = await body(request);
      const plan = data?.plan;
      const count = Math.max(1, Math.min(100, Number(data?.count) || 1));
      const durations = { weekly: 7 * 86400, monthly: 30 * 86400, yearly: 365 * 86400 };
      if (!durations[plan]) return json({ error: "plan_must_be_weekly_monthly_or_yearly" }, 400);
      const issued = [];
      for (let i = 0; i < count; i++) {
        const code = randomCode();
        const id = crypto.randomUUID();
        const result = await env.DB.prepare(`
          INSERT INTO licenses (id, code_hash, plan, duration_seconds, created_at, note)
          VALUES (?, ?, ?, ?, ?, ?)
        `).bind(id, await digest(code), plan, durations[plan], seconds(), String(data?.note || "").slice(0, 120)).run();
        if (result.success) issued.push(code);
      }
      return json({ created: issued.length, plan, codes: issued }, 201);
    }

    if (url.pathname === "/admin/catalog" && request.method === "POST") {
      if (!admin(request, env)) return json({ error: "unauthorized" }, 401);
      const data = await body(request);
      const appId = typeof data?.appId === "string" ? data.appId.trim() : "";
      const title = typeof data?.title === "string" ? data.title.trim() : "";
      const apkKey = typeof data?.apkKey === "string" ? data.apkKey.trim() : "";
      const packageName = typeof data?.packageName === "string" ? data.packageName.trim() : "";
      if (!appId || !title || !apkKey || !packageName) return json({ error: "appId_title_packageName_apkKey_required" }, 400);
      await env.DB.prepare(`
        INSERT INTO app_catalog (app_id, title, description, version, package_name, apk_key, enabled)
        VALUES (?, ?, ?, ?, ?, ?, 1)
        ON CONFLICT(app_id) DO UPDATE SET
          title = excluded.title, description = excluded.description, version = excluded.version,
          package_name = excluded.package_name, apk_key = excluded.apk_key, enabled = 1
      `).bind(appId, title, String(data?.description || "").slice(0, 500),
        String(data?.version || "").slice(0, 40), packageName, apkKey).run();
      return json({ saved: true, appId }, 201);
    }

    if (url.pathname === "/admin/revoke" && request.method === "POST") {
      if (!admin(request, env)) return json({ error: "unauthorized" }, 401);
      const data = await body(request);
      const code = typeof data?.code === "string" ? data.code.trim().toUpperCase() : "";
      if (!code) return json({ error: "code_required" }, 400);
      const result = await env.DB.prepare("UPDATE licenses SET revoked_at = ? WHERE code_hash = ? AND revoked_at IS NULL")
        .bind(seconds(), await digest(code)).run();
      return json({ revoked: result.meta.changes === 1 });
    }
    return json({ error: "not_found" }, 404);
  }
};
