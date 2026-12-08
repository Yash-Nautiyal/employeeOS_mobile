import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:toastification/toastification.dart';

import 'package:employeeos/core/index.dart';
import 'package:employeeos/view/chat/domain/index.dart';
import 'package:employeeos/view/chat/presentation/bloc/chat_bloc.dart';
import 'package:employeeos/view/chat/presentation/pages/layout/index.dart';

class ChatView extends StatefulWidget {
  const ChatView({super.key});

  @override
  State<ChatView> createState() => _ChatViewState();
}

class _ChatViewState extends State<ChatView> {
  late String _currentUserId;

  @override
  void initState() {
    super.initState();
    _currentUserId = context.read<AuthBloc>().state.currentProfile?.id ?? '';

    sl<ChatBloc>()
        .add(StartListeningConversationsEvent(userId: _currentUserId));
    sl<ChatBloc>().add(LoadAvailableUsersEvent(currentUserId: _currentUserId));
  }

  @override
  void dispose() {
    sl<ChatBloc>().add(const ResetChatEvent());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return BlocProvider.value(
      value: sl<ChatBloc>(),
      child: BlocListener<ChatBloc, ChatState>(
        listenWhen: (previous, current) =>
            previous.lastAction != current.lastAction &&
            current.lastAction != null,
        listener: (context, state) {
          final action = state.lastAction;
          if (action == null) return;

          if (action.type == UIActionType.success && action.message != null) {
            showCustomToast(
              context: context,
              title: 'Success',
              description: action.message!,
              type: ToastificationType.success,
            );
          } else if (action.type == UIActionType.error &&
              action.message != null) {
            debugPrint("Error action received: ${action.message}");
            showCustomToast(
              context: context,
              title: 'Error',
              description: action.message!,
              type: ToastificationType.error,
            );
          }
        },
        child: Container(
          padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top),
          color: theme.scaffoldBackgroundColor,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _ShareBanner(),
              BlocBuilder<ChatBloc, ChatState>(
                buildWhen: (previous, current) =>
                    previous.status != current.status ||
                    previous.conversations != current.conversations ||
                    previous.selectedConversation !=
                        current.selectedConversation ||
                    previous.availableUsers != current.availableUsers,
                builder: (context, state) {
                  final onlineParticipants = state.availableUsers
                      .where((user) => user.status == ParticipantStatus.online)
                      .toList();
                  if (state is ChatInitial ||
                      (state.status == ChatStatus.loading &&
                          state.conversations.isEmpty)) {
                    return const Expanded(
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }

                  if (state.status == ChatStatus.error &&
                      state.conversations.isEmpty) {
                    return Expanded(
                      child: Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              'Error loading conversations',
                              style: theme.textTheme.bodyLarge,
                            ),
                            const SizedBox(height: 16),
                            ElevatedButton(
                              onPressed: () {
                                context.read<ChatBloc>().add(
                                    StartListeningConversationsEvent(
                                        userId: _currentUserId));
                              },
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  // Data is loaded (or loading in the background while data exists)
                  final conversations = state.conversations;

                  return Layout(
                    selectedConversation: state.selectedConversation,
                    currentUserId: _currentUserId,
                    conversations: conversations,
                    onlineParticipants: onlineParticipants,
                    onConversationTap: (conv) {
                      context.read<ChatBloc>().add(
                            SelectConversationEvent(
                                conversationId: conv.id,
                                currentUserId: _currentUserId),
                          );
                    },
                  );
                },
              )
            ],
          ),
        ),
      ),
    );
  }
}

/// Shown while a share waits for the user to pick a chat. Opening a thread
/// hands the share to ThreadPage, which shows the send preview.
class _ShareBanner extends StatelessWidget {
  const _ShareBanner();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return BlocBuilder<ShareCubit, ShareState>(
      builder: (context, share) {
        final payload = share.pending;
        if (share.destination != ShareDestination.chat || payload == null) {
          return const SizedBox.shrink();
        }
        final count = payload.files.length;
        final what = count == 0
            ? 'this text'
            : '$count ${count == 1 ? 'file' : 'files'}';
        return Container(
          margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          padding: const EdgeInsets.only(left: 16, right: 4),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainer,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Icon(Icons.ios_share, size: 20, color: theme.colorScheme.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Choose a chat to send $what',
                  style: theme.textTheme.bodyMedium,
                ),
              ),
              TextButton(
                onPressed: () => context.read<ShareCubit>().clear(),
                child: const Text('Cancel'),
              ),
            ],
          ),
        );
      },
    );
  }
}
