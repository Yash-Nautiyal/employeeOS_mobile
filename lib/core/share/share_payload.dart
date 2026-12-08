import 'package:equatable/equatable.dart';
import 'package:path/path.dart' as p;

import 'package:employeeos/core/share/share_limits.dart';

export 'share_limits.dart' show SkipReason, ShareLimits;

/// One file the native side copied into `cacheDir/shared/<uuid>/`.
class SharedItem extends Equatable {
  const SharedItem({
    required this.path,
    required this.name,
    required this.mime,
    required this.size,
  });

  final String path;
  final String name;
  final String mime;
  final int size;

  /// Returns null when [map] has no usable `path` (data comes from another app).
  static SharedItem? fromMap(Map<Object?, Object?> map) {
    final path = map['path'];
    if (path is! String || path.isEmpty) return null;
    final name = map['name'];
    final mime = map['mime'];
    final size = map['size'];
    return SharedItem(
      path: path,
      name: name is String && name.isNotEmpty ? name : p.basename(path),
      mime:
          mime is String && mime.isNotEmpty ? mime : 'application/octet-stream',
      size: size is num ? size.toInt() : 0,
    );
  }

  @override
  List<Object?> get props => [path, name, mime, size];
}

/// A shared file that was left out of the share, and why.
class SkippedItem extends Equatable {
  const SkippedItem(this.name, this.reason);

  final String name;
  final SkipReason reason;

  static SkippedItem? fromMap(Map<Object?, Object?> map) {
    final name = map['name'];
    if (name is! String || name.isEmpty) return null;
    return SkippedItem(name, SkipReason.fromWire(map['reason']));
  }

  @override
  List<Object?> get props => [name, reason];
}

/// The app section a share goes to.
enum ShareDestination {
  chat('/app/chat'),
  files('/app/files'),
  kanban('/app/kanban');

  const ShareDestination(this.route);
  final String route;
}

/// What another app shared into EmployeeOS: files, text, or both.
class SharePayload extends Equatable {
  const SharePayload({
    this.files = const [],
    this.text,
    this.skipped = const [],
    this.destination,
  });

  final List<SharedItem> files;
  final String? text;

  /// Files the user shared that are not in [files] (too big, too many, ...).
  final List<SkippedItem> skipped;

  /// Section picked in the Android share sheet (one share target per
  /// section); null when unknown, which shows the in-app "Send to" sheet.
  final ShareDestination? destination;

  bool get isEmpty => files.isEmpty && text == null;

  /// The `shared/<uuid>/` folders holding [files]; deleted once the share is done.
  Set<String> get folders => files.map((f) => p.dirname(f.path)).toSet();

  /// Whether this share can go to [to]: Files and Kanban need a file.
  bool fits(ShareDestination to) =>
      to == ShareDestination.chat || files.isNotEmpty;

  factory SharePayload.fromMap(Map<Object?, Object?> map) {
    final rawFiles = map['files'];
    final text = map['text'];
    final rawSkipped = map['skipped'];
    final destination = map['destination'];
    return SharePayload(
      files: rawFiles is List
          ? rawFiles
              .whereType<Map<Object?, Object?>>()
              .map(SharedItem.fromMap)
              .whereType<SharedItem>()
              .toList()
          : const [],
      text: text is String && text.trim().isNotEmpty ? text : null,
      skipped: rawSkipped is List
          ? rawSkipped
              .whereType<Map<Object?, Object?>>()
              .map(SkippedItem.fromMap)
              .whereType<SkippedItem>()
              .toList()
          : const [],
      destination: ShareDestination.values
          .where((d) => d.name == destination)
          .firstOrNull,
    );
  }

  @override
  List<Object?> get props => [files, text, skipped, destination];
}
