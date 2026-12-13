part of 'chat_thread_cubit.dart';

enum ChatThreadStatus { loading, loaded, notFound }

/// A message I sent that the thread doesn't show yet: sending, or failed.
final class PendingMessage extends Equatable {
  final String localId;
  final String? text;
  final String? replyTo;
  final List<File> attachments;
  final bool failed;

  /// How many of my messages the thread had when this was sent; once it has
  /// more, the real message has arrived and this one goes.
  final int mineBefore;

  /// The request succeeded; waiting for the stream to deliver it.
  final bool sent;

  const PendingMessage({
    required this.localId,
    this.text,
    this.replyTo,
    this.attachments = const [],
    this.failed = false,
    this.mineBefore = 0,
    this.sent = false,
  });

  PendingMessage copyWith({bool? failed, bool? sent, int? mineBefore}) =>
      PendingMessage(
        localId: localId,
        text: text,
        replyTo: replyTo,
        attachments: attachments,
        failed: failed ?? this.failed,
        mineBefore: mineBefore ?? this.mineBefore,
        sent: sent ?? this.sent,
      );

  @override
  List<Object?> get props =>
      [localId, text, replyTo, attachments, failed, mineBefore, sent];
}

final class ChatThreadState extends Equatable {
  final Conversation? conversation;
  final ChatThreadStatus status;
  final ChatUIAction? lastAction;

  /// Oldest first.
  final List<PendingMessage> pending;

  /// Older messages exist than the ones loaded.
  final bool hasMore;

  /// An older page is on its way.
  final bool loadingOlder;

  const ChatThreadState({
    this.conversation,
    this.status = ChatThreadStatus.loading,
    this.lastAction,
    this.pending = const [],
    this.hasMore = false,
    this.loadingOlder = false,
  });

  ChatThreadState copyWith({
    Conversation? conversation,
    ChatThreadStatus? status,
    ChatUIAction? lastAction,
    List<PendingMessage>? pending,
    bool? hasMore,
    bool? loadingOlder,
  }) {
    return ChatThreadState(
      conversation: conversation ?? this.conversation,
      status: status ?? this.status,
      lastAction: lastAction ?? this.lastAction,
      pending: pending ?? this.pending,
      hasMore: hasMore ?? this.hasMore,
      loadingOlder: loadingOlder ?? this.loadingOlder,
    );
  }

  @override
  List<Object?> get props =>
      [conversation, status, lastAction, pending, hasMore, loadingOlder];
}
