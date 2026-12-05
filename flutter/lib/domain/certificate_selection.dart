class XSignCertificateCandidate {
  const XSignCertificateCandidate({
    required this.expiration,
    required this.revoked,
    required this.hasFiles,
  });

  final DateTime? expiration;
  final bool revoked;
  final bool hasFiles;

  bool isUsableAt(DateTime now) =>
      !revoked && hasFiles && expiration != null && expiration!.isAfter(now);
}

/// Mirrors the original preferred-certificate and bundle-compatibility policy.
class XSignCertificateSelection {
  const XSignCertificateSelection._();

  static int? index({
    required List<XSignCertificateCandidate> candidates,
    required int preferred,
    List<bool>? bundleMatches,
    DateTime? now,
  }) {
    final instant = now ?? DateTime.now();
    bool usable(int index) =>
        candidates[index].isUsableAt(instant);

    final eligible = [
      for (var i = 0; i < candidates.length; i++)
        if (usable(i)) i,
    ];
    if (eligible.isEmpty) return null;

    if (bundleMatches == null) {
      return eligible.contains(preferred) ? preferred : eligible.first;
    }

    bool matches(int index) =>
        bundleMatches.length > index && bundleMatches[index];

    if (eligible.contains(preferred) && matches(preferred)) {
      return preferred;
    }
    for (final candidate in eligible) {
      if (candidate != preferred && matches(candidate)) return candidate;
    }
    return eligible.contains(preferred) ? preferred : eligible.first;
  }
}
