part of 'chat_list_bloc.dart';

enum ChatListStatus { initial, loading, loaded, error }

final class ChatListState extends Equatable {
  final List<Conversation> conversations;
  final ChatListStatus status;
  final ChatUIAction? lastAction;
  final List<Participant> availableUsers;
  final bool isLoadingUsers;

  const ChatListState({
    this.conversations = const [],
    this.status = ChatListStatus.initial,
    this.lastAction,
    this.availableUsers = const [],
    this.isLoadingUsers = false,
  });

  List<Participant> get onlineUsers => availableUsers
      .where((u) => u.status == ParticipantStatus.online)
      .toList();

  Conversation? byId(String id) {
    for (final c in conversations) {
      if (c.id == id) return c;
    }
    return null;
  }

  ChatListState copyWith({
    List<Conversation>? conversations,
    ChatListStatus? status,
    ChatUIAction? lastAction,
    List<Participant>? availableUsers,
    bool? isLoadingUsers,
  }) {
    return ChatListState(
      conversations: conversations ?? this.conversations,
      status: status ?? this.status,
      lastAction: lastAction ?? this.lastAction,
      availableUsers: availableUsers ?? this.availableUsers,
      isLoadingUsers: isLoadingUsers ?? this.isLoadingUsers,
    );
  }

  @override
  List<Object?> get props =>
      [conversations, status, lastAction, availableUsers, isLoadingUsers];
}
