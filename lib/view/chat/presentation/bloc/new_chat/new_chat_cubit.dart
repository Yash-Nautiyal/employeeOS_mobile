import 'dart:io';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:employeeos/view/chat/domain/index.dart';
import 'package:employeeos/view/chat/presentation/bloc/chat_ui_action.dart';

part 'new_chat_state.dart';

/// Starting a chat: pick a person, then the first send creates the
/// conversation. Picking someone you already have a 1:1 with opens that one.
class NewChatCubit extends Cubit<NewChatState> {
  final String currentUserId;
  final CreateConversationUseCase createConversation;

  NewChatCubit({
    required this.currentUserId,
    required this.createConversation,
  }) : super(const NewChatState());

  void pick(Participant participant, List<Conversation> conversations) {
    final existing = conversations.directWith(participant.id);
    if (existing != null) {
      emit(state.copyWith(openConversationId: existing.id));
    } else {
      emit(state.copyWith(participant: participant));
    }
  }

  /// Creates the conversation with the first message. Completes once the
  /// request settled; attachments have been read by then.
  Future<void> send({String? text, List<File>? attachments}) async {
    final participant = state.participant;
    if (participant == null || state.isCreating) return;
    emit(state.copyWith(isCreating: true));
    final result = await createConversation(
      participantIds: [participant.id],
      authorId: currentUserId,
      firstMessageText: text,
      attachments: attachments,
    );
    if (isClosed) return;
    result.fold(
      (failure) => emit(state.copyWith(
        isCreating: false,
        lastAction: ChatUIAction.error(failure.message),
      )),
      (id) => emit(state.copyWith(isCreating: false, openConversationId: id)),
    );
  }
}
