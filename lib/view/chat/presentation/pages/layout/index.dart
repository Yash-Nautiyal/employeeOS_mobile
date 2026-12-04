import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:employeeos/core/index.dart';
import 'package:employeeos/view/chat/domain/index.dart';
import 'package:employeeos/view/chat/presentation/index.dart';

class Layout extends StatefulWidget {
  final Conversation? selectedConversation;
  final String currentUserId;
  final List<Conversation> conversations;
  final Function onConversationTap;
  final List<Participant> onlineParticipants;
  const Layout(
      {super.key,
      required this.selectedConversation,
      required this.currentUserId,
      required this.conversations,
      required this.onConversationTap,
      required this.onlineParticipants});

  @override
  State<Layout> createState() => _LayoutState();
}

class _LayoutState extends State<Layout> {
  bool _isTransitioningToPortraitThread = false;

  @override
  Widget build(BuildContext context) {
    // print("Selected conversation: ${widget.selectedConversation}");
    final theme = Theme.of(context);
    return Expanded(
      child: LayoutBuilder(builder: (context, constraints) {
        final isPortrait = constraints.maxWidth < constraints.maxHeight;
        // --- AUTO-PUSH TO PORTRAIT ROUTE ---
        // Not while a share waits for the user to pick a chat: the stale
        // selection would open (and take the share) without that pick.
        final shareWaitsForChat =
            context.read<ShareCubit>().state.destination ==
                ShareDestination.chat;
        // Nor from a chat page that is being navigated away from (e.g. a
        // share sent to Kanban): the thread would land on the new page.
        final isCurrentRoute = ModalRoute.of(context)?.isCurrent ?? true;
        if (isPortrait &&
            widget.selectedConversation != null &&
            !_isTransitioningToPortraitThread &&
            !shareWaitsForChat &&
            isCurrentRoute) {
          _isTransitioningToPortraitThread = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && !(ModalRoute.of(context)?.isCurrent ?? true)) {
              _isTransitioningToPortraitThread = false;
              return;
            }
            if (mounted) {
              AppChatThreadRoute(
                conversationId: widget.selectedConversation!.id,
                $extra: ChatThreadRouteExtra(
                  conversation: widget.selectedConversation,
                  conversations: widget.conversations,
                  currentUserId: widget.currentUserId,
                ),
              ).push(context).then(
                (_) {
                  if (mounted) {
                    _isTransitioningToPortraitThread = false;
                    // context
                    //     .read<ChatBloc>()
                    //     .add(const ClearSelectedConversationEvent());
                  }
                },
              );
            }
          });
        }

        if (!isPortrait) {
          _isTransitioningToPortraitThread = false;
          return ThreadPageLandscape(
            selectedConversation: widget.selectedConversation,
            currentUserId: widget.currentUserId,
            conversations: widget.conversations,
            onConversationTap: (conv) => widget.onConversationTap(conv),
          );
        }
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Expanded(
              child: ChatNav(
                currentUserId: widget.currentUserId,
                theme: theme,
                conversations: widget.conversations,
                onNewChatLandscape: () => context
                    .read<ChatBloc>()
                    .add(const ClearSelectedConversationEvent()),
                onConversationTap: (conv) {
                  widget.onConversationTap(conv);
                  _isTransitioningToPortraitThread = true;
                  AppChatThreadRoute(
                    conversationId: conv.id,
                    $extra: ChatThreadRouteExtra(
                      conversation: conv,
                      conversations: widget.conversations,
                      currentUserId: widget.currentUserId,
                    ),
                  ).push(context).then((_) {
                    if (mounted) {
                      _isTransitioningToPortraitThread = false;
                      context.read<ChatBloc>().add(SelectConversationEvent(
                          conversationId: '',
                          currentUserId: widget.currentUserId));
                    }
                  });
                },
                onlineParticipants: widget.onlineParticipants,
              ),
            ),
          ],
        );
      }),
    );
  }
}
