# Xsign Android preview

This isolated `android-preview` branch adds a first Android test shell. It does not modify the iOS source, Firebase configuration, dashboard, or database.

The current preview provides the Xsign app shell and APK file picker. APK signing and certificate/key management are not implemented in this first preview build yet.

Build output is published as a GitHub Actions artifact named `Xsign-Android-preview`.


## Subscription API configuration

The Android client reads the HTTPS service base URL from the Gradle property `SUBSCRIPTION_API_BASE_URL`. For GitHub Actions, configure a repository Actions **Variable** with that exact name and value, for example `https://your-worker.your-subdomain.workers.dev`. It is a public endpoint, not an admin secret. If it is empty, the app deliberately keeps activation unavailable.

The app loads the public catalog from `GET /v1/catalog`. Each app's download action first checks `POST /v1/status`, then requests the APK through `POST /v1/download`; the Worker streams it from private R2 storage only after checking the license. No admin token or R2 credential is embedded in the APK.

The Worker and D1/R2 resources still need to be deployed/configured in an account you control. No real apps appear until their permitted APK files are uploaded to the private R2 bucket and their metadata is added using the protected admin endpoint.
