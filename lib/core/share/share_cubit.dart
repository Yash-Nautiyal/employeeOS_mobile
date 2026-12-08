// Share into EmployeeOS: the one place that knows about an incoming share.
//
// API for feature screens (Chat, Files, Kanban):
//   final share = context.read<ShareCubit>().state;
//   if (share.destination == ShareDestination.chat) {
//     final payload = share.pending!; // files (path/name/mime/size) + text
//     ...prefill your upload UI...
//   }
//   context.read<ShareCubit>().clear(); // after sending OR cancelling
//   cubit.clear(after: uploadDone);      // hide now, delete files once uploaded
//
// - `pending`: the payload, set until someone calls clear().
// - `destination`: null while the "Send to" sheet is up; set once the user
//   picks a section, or on receive when the Android share target already
//   named one that fits. The app navigates to that section's route.
// - clear() deletes the payload's `cacheDir/shared/<uuid>/` folder, so copy
//   or upload the files before calling it.
// - A new share replaces the pending one (old folder deleted, destination
//   reset), so screens should react to state changes, not read it once.
// - Files over ShareLimits are dropped on receive and listed in `skipped`
//   until the app shows a toast and calls skippedShown().
//
// The sheet itself lives in share_sheet_listener.dart.

import 'dart:async';
import 'dart:io';

import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import 'package:employeeos/core/share/share_intent_service.dart';
import 'package:employeeos/core/share/share_payload.dart';

export 'share_payload.dart';

class ShareState extends Equatable {
  const ShareState({this.pending, this.destination, this.skipped = const []});

  final SharePayload? pending;
  final ShareDestination? destination;

  /// Files from the latest share that were left out; not yet told to the user.
  final List<SkippedItem> skipped;

  bool get awaitingDestination => pending != null && destination == null;

  @override
  List<Object?> get props => [pending, destination, skipped];
}

class ShareCubit extends Cubit<ShareState> {
  ShareCubit({
    ShareIntentService? service,
    Future<Directory> Function()? cacheDir,
  })  : _service = service ?? ShareIntentService(),
        // Android's getTemporaryDirectory() is Context.getCacheDir().
        _cacheDir = cacheDir ?? getTemporaryDirectory,
        super(const ShareState());

  final ShareIntentService _service;
  final Future<Directory> Function() _cacheDir;
  StreamSubscription<SharePayload>? _subscription;

  /// [state.pending] as received, before limits dropped any files.
  SharePayload? _pendingRaw;

  /// Call once at app start: listens for shares, then cleans folders left
  /// over from earlier runs (killed mid-share, never sent or cancelled).
  Future<void> start() async {
    _subscription = _service.shares.listen(receive);
    final initial = await _service.initialShare();
    if (initial != null) await receive(initial);
    await purgeStale();
    if (kDebugMode) await _injectDebugShare();
  }

  /// Makes [payload] the pending share, replacing (and deleting) any older
  /// one. Files over [ShareLimits] are deleted and reported in `skipped`.
  Future<void> receive(SharePayload payload) async {
    final old = state.pending;
    // The same share can arrive via both channels; don't delete its own files.
    if (old != null && payload == _pendingRaw) return;

    final kept = <SharedItem>[];
    final rejected = <SharedItem>[];
    final skipped = [...payload.skipped];
    for (final (i, file) in payload.files.indexed) {
      final reason = ShareLimits.reject(file, i);
      if (reason == null) {
        kept.add(file);
      } else {
        rejected.add(file);
        skipped.add(SkippedItem(file.name, reason));
      }
    }
    final usable = SharePayload(files: kept, text: payload.text);

    if (usable.isEmpty) {
      // Nothing to send: keep any older share, just report what was dropped.
      if (skipped.isNotEmpty) {
        emit(ShareState(
          pending: old,
          destination: state.destination,
          skipped: skipped,
        ));
      }
    } else {
      _pendingRaw = payload;
      final preset = payload.destination;
      emit(ShareState(
        pending: usable,
        // A preset that no longer fits (e.g. every file dropped) asks again.
        destination: preset != null && usable.fits(preset) ? preset : null,
        skipped: skipped,
      ));
    }

    for (final file in rejected) {
      await _deleteSharedFile(file.path);
    }
    await _deleteFolders({
      if (!usable.isEmpty && old != null) ...old.folders,
      ...payload.folders,
    }.difference(state.pending?.folders ?? const {}));
  }

  /// Call once the `skipped` files have been shown to the user.
  void skippedShown() {
    if (state.skipped.isEmpty) return;
    emit(ShareState(pending: state.pending, destination: state.destination));
  }

  void chooseDestination(ShareDestination destination) {
    if (state.pending == null) return;
    emit(ShareState(pending: state.pending, destination: destination));
  }

  /// Ends the share and deletes its files. Pass [after] (e.g. an upload) to
  /// end the share now but keep the files until that future settles.
  Future<void> clear({Future<void>? after}) async {
    final old = state.pending;
    emit(const ShareState());
    if (old == null) return;
    try {
      await after;
    } catch (_) {
      // Failed uploads still release the files.
    }
    await _deleteFolders(old.folders);
  }

  /// Deletes `shared/` subfolders older than [maxAge], except the pending one.
  /// The age check spares a folder the native side is still copying into.
  Future<void> purgeStale(
      {Duration maxAge = const Duration(minutes: 5)}) async {
    try {
      final root = Directory(p.join((await _cacheDir()).path, 'shared'));
      if (!await root.exists()) return;
      final keep = state.pending?.folders ?? const <String>{};
      final cutoff = DateTime.now().subtract(maxAge);
      await for (final entry in root.list()) {
        if (entry is! Directory || keep.contains(entry.path)) continue;
        if ((await entry.stat()).modified.isBefore(cutoff)) {
          await entry.delete(recursive: true);
        }
      }
    } on FileSystemException catch (e) {
      debugPrint('[Share] purge failed: ${e.message}');
    }
  }

  Future<void> _deleteSharedFile(String path) async {
    // Only ever delete `.../shared/<uuid>/<file>`; paths come from another process.
    if (p.basename(p.dirname(p.dirname(path))) != 'shared') return;
    try {
      final file = File(path);
      if (await file.exists()) await file.delete();
    } on FileSystemException catch (e) {
      debugPrint('[Share] delete failed: ${e.message}');
    }
  }

  Future<void> _deleteFolders(Iterable<String> folders) async {
    for (final folder in folders) {
      // Only ever delete `.../shared/<uuid>`; paths come from another process.
      if (p.basename(p.dirname(folder)) != 'shared') continue;
      try {
        final dir = Directory(folder);
        if (await dir.exists()) await dir.delete(recursive: true);
      } on FileSystemException catch (e) {
        debugPrint('[Share] delete failed: ${e.message}');
      }
    }
  }

  /// Debug-only stand-in for the native side:
  /// `flutter run --dart-define=FAKE_SHARE=files` (or `text`).
  Future<void> _injectDebugShare() async {
    const kind = String.fromEnvironment('FAKE_SHARE');
    if (kind.isEmpty) return;
    if (kind == 'text') {
      receive(const SharePayload(text: 'Shared text from FAKE_SHARE'));
      return;
    }
    final dir = Directory(
      p.join((await _cacheDir()).path, 'shared', const Uuid().v4()),
    );
    await dir.create(recursive: true);
    final file = File(p.join(dir.path, 'fake_share.txt'));
    await file.writeAsString('Hello from FAKE_SHARE');
    receive(SharePayload(
      files: [
        SharedItem(
          path: file.path,
          name: 'fake_share.txt',
          mime: 'text/plain',
          size: await file.length(),
        ),
      ],
      text: 'Caption from FAKE_SHARE',
    ));
  }

  @override
  Future<void> close() {
    _subscription?.cancel();
    return super.close();
  }
}
