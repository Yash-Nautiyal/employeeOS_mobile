import 'dart:async';
import 'dart:io';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:employeeos/view/chat/domain/index.dart';
import 'package:employeeos/view/chat/presentation/bloc/chat_ui_action.dart';

part 'chat_thread_state.dart';

/// One open conversation: its live messages, sending and reactions.
/// Created per thread, so a closed thread's stream can never leak into
/// another one.
class ChatThreadCubit extends Cubit<ChatThreadState> {
  final String conversationId;
  final String currentUserId;
  final ListenToMessagesUseCase listenToMessages;
  final SendMessageUseCase sendMessage;
  final AddReactionUseCase addReaction;
  final MarkConversationAsReadUseCase markConversationAsRead;

  StreamSubscription? _subscription;
  int _nextLocalId = 0;

  ChatThreadCubit({
    required this.conversationId,
    required this.currentUserId,
    required this.listenToMessages,
    required this.sendMessage,
    required this.addReaction,
    required this.markConversationAsRead,
    Conversation? initial,
  }) : super(ChatThreadState(
          conversation: initial,
          status: initial == null
              ? ChatThreadStatus.loading
              : ChatThreadStatus.loaded,
        ));

  /// Follows the thread and marks it read.
  void start() {
    _subscription?.cancel();
    _subscription = listenToMessages(conversationId).listen((result) {
      if (isClosed) return;
      result.fold(
        // Keep showing what we have and toast the error; with nothing to
        // show, the "not found" screen says it.
        (failure) => emit(state.conversation == null
            ? state.copyWith(status: ChatThreadStatus.notFound)
            : state.copyWith(lastAction: ChatUIAction.error(failure.message))),
        (conversation) {
          final hadUnread = state.conversation != null &&
              _theirs(conversation) > _theirs(state.conversation!);
          emit(state.copyWith(
            conversation: conversation,
            status: ChatThreadStatus.loaded,
            pending: _settle(state.pending, _mine(conversation)),
          ));
          // A new message from them while the thread is open is read.
          if (hadUnread) {
            markConversationAsRead(
                conversationId: conversationId, userId: currentUserId);
          }
        },
      );
    });
    markConversationAsRead(
        conversationId: conversationId, userId: currentUserId);
  }

  /// Shows the message as pending at once, then sends it. Completes once
  /// the request settled; attachments have been read by then.
  Future<void> send({
    String? text,
    String? replyTo,
    List<File>? attachments,
  }) {
    final message = PendingMessage(
      localId: 'local-${_nextLocalId++}',
      text: text,
      replyTo: replyTo,
      attachments: attachments ?? const [],
      mineBefore: _mineNow,
    );
    emit(state.copyWith(pending: [...state.pending, message]));
    return _deliver(message);
  }

  /// Sends a failed message again.
  Future<void> retry(String localId) {
    final message = _pendingById(localId);
    if (message == null || !message.failed) return Future.value();
    final again = message.copyWith(failed: false, mineBefore: _mineNow);
    _replacePending(again);
    return _deliver(again);
  }

  /// Drops a failed message.
  void discard(String localId) => emit(state.copyWith(
        pending: [
          for (final p in state.pending)
            if (p.localId != localId) p,
        ],
      ));

  Future<void> _deliver(PendingMessage message) async {
    final result = await sendMessage(
      conversationId: conversationId,
      authorId: currentUserId,
      text: message.text,
      replyTo: message.replyTo,
      attachments: message.attachments.isEmpty ? null : message.attachments,
    );
    if (isClosed) return;
    result.fold(
      (failure) {
        _replacePending(message.copyWith(failed: true));
        _error(failure.message);
      },
      // The stream may already have the real message; else it drops this
      // once it does.
      (_) => emit(state.copyWith(
        pending: _settle(
          [
            for (final p in state.pending)
              p.localId == message.localId ? p.copyWith(sent: true) : p,
          ],
          _mineNow,
        ),
      )),
    );
  }

  /// Drops sent messages the thread now shows, oldest first: each needs one
  /// more message of mine than it saw when sent.
  List<PendingMessage> _settle(List<PendingMessage> pending, int mine) {
    final kept = <PendingMessage>[];
    var arrived = 0; // sent ones already matched to a real message
    for (final p in pending) {
      if (p.sent && mine > p.mineBefore + arrived) {
        arrived++;
      } else {
        kept.add(p);
      }
    }
    return kept;
  }

  int get _mineNow =>
      state.conversation == null ? 0 : _mine(state.conversation!);

  int _mine(Conversation c) =>
      c.messages.where((m) => m.authorId == currentUserId).length;

  int _theirs(Conversation c) => c.messages.length - _mine(c);

  PendingMessage? _pendingById(String localId) {
    for (final p in state.pending) {
      if (p.localId == localId) return p;
    }
    return null;
  }

  void _replacePending(PendingMessage message) => emit(state.copyWith(
        pending: [
          for (final p in state.pending)
            p.localId == message.localId ? message : p,
        ],
      ));

  Future<void> react({required String messageId, required String emoji}) async {
    final result = await addReaction(
      conversationId: conversationId,
      messageId: messageId,
      emoji: emoji,
      userId: currentUserId,
    );
    result.fold((failure) => _error(failure.message), (_) {});
  }

  void _error(String message) {
    if (!isClosed) {
      emit(state.copyWith(lastAction: ChatUIAction.error(message)));
    }
  }

  @override
  Future<void> close() {
    _subscription?.cancel();
    return super.close();
  }
}
