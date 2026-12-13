import 'package:employeeos/core/index.dart';

/// The chat share this thread should open now, or null.
///
/// [handled] is the last payload this thread already opened, so rebuilds
/// don't reopen it while a newer share still does. [hasTarget] is false
/// until there is someone to send to (new chat: no participant picked yet).
SharePayload? chatShareToOpen(
  ShareState share, {
  required SharePayload? handled,
  required bool hasTarget,
}) {
  final payload = share.pending;
  if (share.destination != ShareDestination.chat || payload == null) {
    return null;
  }
  if (!hasTarget || payload == handled) return null;
  return payload;
}
