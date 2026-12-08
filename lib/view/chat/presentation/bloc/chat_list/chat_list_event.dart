part of 'chat_list_bloc.dart';

sealed class ChatListEvent extends Equatable {
  const ChatListEvent();

  @override
  List<Object?> get props => [];
}

/// Start (or restart) following [userId]'s conversations.
final class ChatListStarted extends ChatListEvent {
  final String userId;
  const ChatListStarted({required this.userId});

  @override
  List<Object?> get props => [userId];
}

/// Load the people [currentUserId] can chat with. Fetched once.
final class ChatUsersRequested extends ChatListEvent {
  final String currentUserId;
  const ChatUsersRequested({required this.currentUserId});

  @override
  List<Object?> get props => [currentUserId];
}

final class _ChatListUpdated extends ChatListEvent {
  final Either<Failure, List<Conversation>> result;
  const _ChatListUpdated(this.result);
}
