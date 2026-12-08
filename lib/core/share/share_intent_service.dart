import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'package:employeeos/core/share/share_payload.dart';

/// Talks to the native share receiver (Android `MainActivity`).
///
/// Cold start: the share that launched the app is fetched once with
/// [initialShare]. Warm start: shares arriving while the app runs come
/// through [shares].
class ShareIntentService {
  static const _methods = MethodChannel('employeeos/share/methods');
  static const _events = EventChannel('employeeos/share/events');

  /// The share that launched the app, or null. Also null when the native
  /// side is missing (iOS for now) or answers with something unreadable.
  Future<SharePayload?> initialShare() async {
    try {
      final raw = await _methods.invokeMethod<Object?>('getInitialShare');
      return _parse(raw);
    } on MissingPluginException {
      return null;
    } on PlatformException catch (e) {
      debugPrint('[Share] getInitialShare failed: ${e.message}');
      return null;
    }
  }

  /// Shares received while the app is running. Without a native side,
  /// Flutter logs one MissingPluginException on listen and the stream stays
  /// empty; it never crashes.
  Stream<SharePayload> get shares => _events
      .receiveBroadcastStream()
      .handleError((Object e) => debugPrint('[Share] event error: $e'))
      .map(_parse)
      .where((payload) => payload != null)
      .cast<SharePayload>();

  static SharePayload? _parse(Object? raw) {
    if (raw is! Map) return null;
    final payload = SharePayload.fromMap(raw.cast<Object?, Object?>());
    // Nothing usable but skipped files still reaches the cubit, which tells
    // the user why nothing arrived.
    return payload.isEmpty && payload.skipped.isEmpty ? null : payload;
  }
}
