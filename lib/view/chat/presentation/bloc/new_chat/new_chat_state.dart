part of 'new_chat_cubit.dart';

final class NewChatState extends Equatable {
  /// Who the new chat is with, once picked.
  final Participant? participant;
  final bool isCreating;

  /// Set when the UI should open this conversation instead (existing 1:1,
  /// or the one just created).
  final String? openConversationId;
  final ChatUIAction? lastAction;

  const NewChatState({
    this.participant,
    this.isCreating = false,
    this.openConversationId,
    this.lastAction,
  });

  NewChatState copyWith({
    Participant? participant,
    bool? isCreating,
    String? openConversationId,
    ChatUIAction? lastAction,
  }) {
    return NewChatState(
      participant: participant ?? this.participant,
      isCreating: isCreating ?? this.isCreating,
      openConversationId: openConversationId ?? this.openConversationId,
      lastAction: lastAction ?? this.lastAction,
    );
  }

  @override
  List<Object?> get props =>
      [participant, isCreating, openConversationId, lastAction];
}
