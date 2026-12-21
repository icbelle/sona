final class AppReleaseInfo {
  const AppReleaseInfo({
    required this.version,
    required this.tagName,
    required this.releaseNotes,
    required this.downloadUrl,
    required this.assetName,
    required this.assetSizeBytes,
    required this.publishedAt,
    this.sha256Digest,
  });

  final String version;
  final String tagName;
  final String releaseNotes;
  final Uri downloadUrl;
  final String assetName;
  final int assetSizeBytes;
  final DateTime? publishedAt;
  final String? sha256Digest;
}

final _semver = RegExp(
  r'^[vV]?(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)'
  r'(?:-([0-9A-Za-z-]+(?:\.[0-9A-Za-z-]+)*))?'
  r'(?:\+[0-9A-Za-z-]+(?:\.[0-9A-Za-z-]+)*)?$',
);
final _digits = RegExp(r'^\d+$');

/// Compares SemVer precedence, ignoring a leading v and build metadata.
/// Invalid versions are never considered newer.
bool isNewerVersion(String latest, String current) {
  final left = _semver.firstMatch(latest.trim());
  final right = _semver.firstMatch(current.trim());
  if (left == null || right == null) return false;

  final leftPre = left[4]?.split('.');
  final rightPre = right[4]?.split('.');
  if ([
    ...?leftPre,
    ...?rightPre,
  ].any((id) => id.length > 1 && id.startsWith('0') && _digits.hasMatch(id))) {
    return false;
  }
  for (var index = 1; index <= 3; index++) {
    final comparison = _compareNumeric(left[index]!, right[index]!);
    if (comparison != 0) return comparison > 0;
  }
  if (leftPre == null || rightPre == null) {
    return leftPre == null && rightPre != null;
  }
  for (
    var index = 0;
    index < leftPre.length && index < rightPre.length;
    index++
  ) {
    final a = leftPre[index];
    final b = rightPre[index];
    if (a == b) continue;
    final aNumeric = _digits.hasMatch(a);
    final bNumeric = _digits.hasMatch(b);
    if (aNumeric != bNumeric) return bNumeric;
    return (aNumeric ? _compareNumeric(a, b) : a.compareTo(b)) > 0;
  }
  return leftPre.length > rightPre.length;
}

int _compareNumeric(String a, String b) =>
    a.length == b.length ? a.compareTo(b) : a.length.compareTo(b.length);
