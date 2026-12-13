import 'dart:async';
import 'dart:io';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:employeeos/view/chat/domain/index.dart';
import 'package:employeeos/view/chat/presentation/bloc/chat_ui_action.dart';

part 'chat_thread_state.dart';

/// One open conversation: its live messages, older pages, sending and
/// reactions.
/// Created per thread, so a closed thread's stream can never leak into
/// another one.
class ChatThreadCubit extends Cubit<ChatThreadState> {
  final String conversationId;
  final String currentUserId;
  final ListenToMessagesUseCase listenToMessages;
  final GetOlderMessagesUseCase getOlderMessages;
  final RefreshMessagesUseCase refreshMessages;
  final SendMessageUseCase sendMessage;
  final AddReactionUseCase addReaction;
  final MarkConversationAsReadUseCase markConversationAsRead;

  StreamSubscription? _subscription;
  int _nextLocalId = 0;

  /// Only my messages sent since this opened settle pending ones, so loading
  /// older pages can't. created_at is the server's clock, so allow for this
  /// device's clock running ahead of it.
  /// shortcut: a device clock more than 10 min fast still strands pending
  /// sends; compare against a server timestamp if that shows up.
  final DateTime _openedAt =
      DateTime.now().subtract(const Duration(minutes: 10));

  /// The first snapshot replaces what the list seeded; later ones merge.
  bool _snapshotSeen = false;

  /// After a failed older page, scrolling waits until then to ask again.
  DateTime? _olderRetryAt;

  /// At most one read receipt per window; a message that lands inside it
  /// gets one more write when it ends.
  static const markReadEvery = Duration(seconds: 3);
  Timer? _markReadWait;
  bool _markReadAgain = false;

  ChatThreadCubit({
    required this.conversationId,
    required this.currentUserId,
    required this.listenToMessages,
    required this.getOlderMessages,
    required this.refreshMessages,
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
        _apply,
      );
    });
    _markRead();
  }

  void _markRead() {
    if (_markReadWait != null) {
      _markReadAgain = true;
      return;
    }
    markConversationAsRead(
        conversationId: conversationId, userId: currentUserId);
    _markReadWait = Timer(markReadEvery, () {
      _markReadWait = null;
      if (_markReadAgain && !isClosed) {
        _markReadAgain = false;
        _markRead();
      }
    });
  }

  void _apply(ThreadUpdate update) {
    switch (update) {
      case ThreadSnapshot(:final conversation, :final hasMore):
        final first = !_snapshotSeen;
        _snapshotSeen = true;
        _show(
          // Later snapshots keep the older pages already loaded.
          first
              ? conversation.messages
              : _merge(_messages, conversation.messages),
          from: conversation,
          hasMore: first ? hasMore : null,
          markNew: !first,
        );
      case MessagesChanged(:final messages):
        _show(_merge(_messages, messages), markNew: true);
      case MessageRemoved(:final messageId):
        _show([
          for (final m in _messages)
            if (m.dbId != messageId) m,
        ]);
      case ReactionChanged():
        final target = _reactionTarget(update);
        if (target != null) _refresh(target);
    }
  }

  /// Loads the page before the oldest loaded message.
  Future<void> loadOlder() async {
    final retryAt = _olderRetryAt;
    if (!state.hasMore ||
        state.loadingOlder ||
        _messages.isEmpty ||
        (retryAt != null && DateTime.now().isBefore(retryAt))) {
      return;
    }
    emit(state.copyWith(loadingOlder: true));
    final result = await getOlderMessages(
        conversationId: conversationId, before: _messages.first);
    if (isClosed) return;
    result.fold(
      (failure) {
        _olderRetryAt = DateTime.now().add(const Duration(seconds: 5));
        emit(state.copyWith(
          loadingOlder: false,
          lastAction: ChatUIAction.error(failure.message),
        ));
      },
      (page) {
        _olderRetryAt = null;
        _show(_merge(_messages, page.messages),
            hasMore: page.hasMore, loadingOlder: false);
      },
    );
  }

  List<ChatMessage> get _messages =>
      state.conversation?.messages ?? const <ChatMessage>[];

  /// Emits [messages] as the thread; [from] gives a fresh header.
  void _show(
    List<ChatMessage> messages, {
    Conversation? from,
    bool? hasMore,
    bool? loadingOlder,
    bool markNew = false,
  }) {
    final before = state.conversation;
    final header = from ?? before;
    // A change before anything loaded; the first snapshot will have it.
    if (header == null) return;
    final conversation = Conversation(
      id: header.id,
      name: header.name,
      participants: header.participants,
      messages: messages,
      type: header.type,
      unreadCount: header.unreadCount,
    );
    emit(state.copyWith(
      conversation: conversation,
      status: ChatThreadStatus.loaded,
      hasMore: hasMore,
      loadingOlder: loadingOlder,
      pending: _settle(state.pending, _mine(conversation)),
    ));
    // A new message from them while the thread is open is read.
    if (markNew && before != null && _newFromThem(before, conversation)) {
      _markRead();
    }
  }

  bool _newFromThem(Conversation before, Conversation now) {
    final seen = {for (final m in before.messages) m.dbId};
    return now.messages
        .any((m) => m.authorId != currentUserId && !seen.contains(m.dbId));
  }

  /// Replaces every part of each incoming message, oldest first. Parts of
  /// one message keep their order.
  static List<ChatMessage> _merge(
      List<ChatMessage> current, List<ChatMessage> incoming) {
    final replaced = {for (final m in incoming) m.dbId};
    final all = [
      for (final m in current)
        if (!replaced.contains(m.dbId)) m,
      ...incoming,
    ];
    // Same order as the server: created_at, then id.
    final order = List.generate(all.length, (i) => i)
      ..sort((a, b) {
        final byTime = all[a].createdAt.compareTo(all[b].createdAt);
        if (byTime != 0) return byTime;
        final byId = all[a].dbId.compareTo(all[b].dbId);
        return byId != 0 ? byId : a - b;
      });
    return [for (final i in order) all[i]];
  }

  /// The loaded message a reaction change is about, if any.
  String? _reactionTarget(ReactionChanged change) {
    for (final m in _messages) {
      if (m.dbId == change.messageId ||
          (change.reactionId != null &&
              m.reactions.any((r) => r.id == change.reactionId))) {
        return m.dbId;
      }
    }
    return null;
  }

  Future<void> _refresh(String messageId) async {
    final result = await refreshMessages(
        conversationId: conversationId, messageIds: [messageId]);
    if (isClosed) return;
    result.fold(
      (failure) => _error(failure.message),
      (messages) => _show(_merge(_messages, messages)),
    );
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

  /// My messages since this opened; one per message, not per part.
  int _mine(Conversation c) => {
        for (final m in c.messages)
          if (m.authorId == currentUserId && !m.createdAt.isBefore(_openedAt))
            m.dbId,
      }.length;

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
    _markReadWait?.cancel();
    return super.close();
  }
}
