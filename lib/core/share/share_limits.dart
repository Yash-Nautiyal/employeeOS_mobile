import 'package:path/path.dart' as p;

import 'package:employeeos/core/share/share_payload.dart';

/// What a share may contain. The one place these limits live in Dart;
/// MainActivity.kt mirrors [maxFileBytes] and [maxFiles] so it never copies
/// what would be rejected here.
abstract final class ShareLimits {
  /// Per file. Shared files are read fully into memory before upload.
  static const int maxFileBytes = 25 * 1024 * 1024;
  static const int maxFiles = 10;

  /// Installers and scripts: never useful in chat/files/tasks, and the
  /// uploads end up behind public URLs.
  static const Set<String> blockedExtensions = {
    'apk',
    'aab',
    'xapk',
    'apks',
    'exe',
    'msi',
    'bat',
    'cmd',
    'com',
    'scr',
    'ps1',
    'sh',
    'jar',
    'dll',
    'ipa',
    'dmg',
    'pkg',
  };

  static const String maxFileLabel = '${maxFileBytes ~/ (1024 * 1024)} MB';

  /// Why [file] can't be shared, or null when it can. [index] is its
  /// position in the share (for the count cap).
  static SkipReason? reject(SharedItem file, int index) {
    if (index >= maxFiles) return SkipReason.tooMany;
    if (file.size > maxFileBytes) return SkipReason.tooLarge;
    final ext = p.extension(file.name).replaceFirst('.', '').toLowerCase();
    if (blockedExtensions.contains(ext) ||
        file.mime == 'application/vnd.android.package-archive') {
      return SkipReason.blockedType;
    }
    return null;
  }

  /// One-line toast text for files left out of a share.
  static String describe(List<SkippedItem> skipped) {
    String names(SkipReason r) =>
        skipped.where((s) => s.reason == r).map((s) => s.name).join(', ');
    return [
      for (final r in SkipReason.values)
        if (skipped.any((s) => s.reason == r)) '${r.label}: ${names(r)}',
    ].join('\n');
  }
}

enum SkipReason {
  tooLarge('too_large', 'Over ${ShareLimits.maxFileLabel}'),
  tooMany('too_many', 'Over ${ShareLimits.maxFiles} files'),
  blockedType('blocked_type', 'File type not allowed'),
  unreadable('unreadable', "Couldn't read");

  const SkipReason(this.wire, this.label);

  /// Value used by the native side.
  final String wire;
  final String label;

  static SkipReason fromWire(Object? value) =>
      values.firstWhere((r) => r.wire == value, orElse: () => unreadable);
}
