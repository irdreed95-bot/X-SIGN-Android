import 'package:flutter_test/flutter_test.dart';
import 'package:x_sign/domain/certificate_selection.dart';

void main() {
  final now = DateTime.utc(2026, 12, 1);
  final future = DateTime.utc(2027, 12, 1);

  test('keeps a usable preferred certificate when no bundle list is supplied', () {
    final candidates = [
      XSignCertificateCandidate(expiration: future, revoked: false, hasFiles: true),
      XSignCertificateCandidate(expiration: future, revoked: false, hasFiles: true),
    ];
    expect(
      XSignCertificateSelection.index(
        candidates: candidates,
        preferred: 1,
        now: now,
      ),
      1,
    );
  });

  test('prefers a compatible usable certificate, then falls back safely', () {
    final candidates = [
      XSignCertificateCandidate(expiration: future, revoked: false, hasFiles: true),
      XSignCertificateCandidate(expiration: future, revoked: false, hasFiles: true),
      XSignCertificateCandidate(expiration: future, revoked: true, hasFiles: true),
    ];
    expect(
      XSignCertificateSelection.index(
        candidates: candidates,
        preferred: 0,
        bundleMatches: [false, true, true],
        now: now,
      ),
      1,
    );
    expect(
      XSignCertificateSelection.index(
        candidates: candidates,
        preferred: 0,
        bundleMatches: [false, false, true],
        now: now,
      ),
      0,
    );
  });

  test('excludes expired, revoked and incomplete certificates', () {
    final candidates = [
      XSignCertificateCandidate(
        expiration: DateTime.utc(2026, 11, 30),
        revoked: false,
        hasFiles: true,
      ),
      XSignCertificateCandidate(expiration: future, revoked: true, hasFiles: true),
      XSignCertificateCandidate(expiration: future, revoked: false, hasFiles: false),
    ];
    expect(
      XSignCertificateSelection.index(
        candidates: candidates,
        preferred: 0,
        now: now,
      ),
      isNull,
    );
  });
}
