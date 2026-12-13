import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:employeeos/core/index.dart';
import 'package:employeeos/view/chat/domain/index.dart';
import 'package:employeeos/view/chat/presentation/bloc/chat_ui_action.dart';

part 'chat_list_event.dart';
part 'chat_list_state.dart';

/// The signed-in user's conversations (live) and the people they can chat
/// with. Lives as long as the chat screen.
class ChatListBloc extends Bloc<ChatListEvent, ChatListState> {
  final ListenToConversationsUseCase listenToConversations;
  final GetAvailableUsersUseCase getAvailableUsers;

  StreamSubscription? _inboxSubscription;

  ChatListBloc({
    required this.listenToConversations,
    required this.getAvailableUsers,
  }) : super(const ChatListState()) {
    on<ChatListStarted>(_onStarted);
    on<_ChatListUpdated>(_onUpdated);
    on<ChatUsersRequested>(_onUsersRequested);
  }

  void _onStarted(ChatListStarted event, Emitter<ChatListState> emit) {
    emit(state.copyWith(status: ChatListStatus.loading));
    _inboxSubscription?.cancel();
    _inboxSubscription = listenToConversations(event.userId).listen(
      (result) => add(_ChatListUpdated(result)),
    );
  }

  void _onUpdated(_ChatListUpdated event, Emitter<ChatListState> emit) {
    event.result.fold(
      (failure) => emit(state.copyWith(
        status: ChatListStatus.error,
        lastAction: ChatUIAction.error(failure.message),
      )),
      (conversations) => emit(state.copyWith(
        conversations: conversations,
        status: ChatListStatus.loaded,
      )),
    );
  }

  Future<void> _onUsersRequested(
    ChatUsersRequested event,
    Emitter<ChatListState> emit,
  ) async {
    if (state.availableUsers.isNotEmpty || state.isLoadingUsers) return;
    emit(state.copyWith(isLoadingUsers: true));
    final result = await getAvailableUsers(event.currentUserId);
    result.fold(
      (_) => emit(state.copyWith(
        isLoadingUsers: false,
        lastAction: ChatUIAction.error('Failed to load users'),
      )),
      (users) => emit(state.copyWith(
        availableUsers: users,
        isLoadingUsers: false,
      )),
    );
  }

  @override
  Future<void> close() {
    _inboxSubscription?.cancel();
    return super.close();
  }
}
