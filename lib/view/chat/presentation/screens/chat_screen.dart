import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'package:employeeos/core/index.dart';
import 'package:employeeos/view/chat/domain/index.dart';
import 'package:employeeos/view/chat/presentation/index.dart';

/// The chat feature's one page.
///
/// The route decides what is open ([conversationId], [isNewChat]); the
/// available space decides the layout:
/// - narrow: list, with the open conversation stacked on top (swipe back);
/// - wide: the rail beside the open conversation.
/// Rotating only switches layout; nothing navigates.
class ChatScreen extends StatelessWidget {
  const ChatScreen({super.key, this.conversationId, this.isNewChat = false});

  final String? conversationId;
  final bool isNewChat;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) {
        final userId = context.read<AuthBloc>().state.currentProfile?.id ?? '';
        return ChatListBloc(
          listenToConversations: sl<ListenToConversationsUseCase>(),
          getAvailableUsers: sl<GetAvailableUsersUseCase>(),
        )
          ..add(ChatListStarted(userId: userId))
          ..add(ChatUsersRequested(currentUserId: userId));
      },
      child: _ChatScreenBody(
        conversationId: conversationId,
        isNewChat: isNewChat,
      ),
    );
  }
}

class _ChatScreenBody extends StatefulWidget {
  const _ChatScreenBody({this.conversationId, required this.isNewChat});

  final String? conversationId;
  final bool isNewChat;

  @override
  State<_ChatScreenBody> createState() => _ChatScreenBodyState();
}

class _ChatScreenBodyState extends State<_ChatScreenBody> {
  static const _listPageKey = ValueKey('list');
  static const _newChatKey = 'new';

  final _navigatorKey = GlobalKey<NavigatorState>();
  // A nested Navigator gets no HeroController from the app; the switch needs one.
  final _heroController = HeroController();

  @override
  void dispose() {
    _heroController.dispose();
    super.dispose();
  }

  // One key per open conversation, so its state (draft, reply, scroll)
  // moves with it when the layout switches.
  final _paneKeys = <String, GlobalKey>{};

  late final String _currentUserId =
      context.read<AuthBloc>().state.currentProfile?.id ?? '';

  void _open(String id) => context.go(ChatPaths.conversation(id));
  void _newChat() => context.go(ChatPaths.newChat);
  void _close() => context.go(ChatPaths.root);

  /// The conversation pane; a null [id] is a new chat.
  Widget _pane(String? id) => ChatConversationScreen(
        key: _paneKeys.putIfAbsent(id ?? _newChatKey, GlobalKey.new),
        conversationId: id,
        onOpenConversation: _open,
        onBack: _close,
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return BlocListener<ChatListBloc, ChatListState>(
      listenWhen: (previous, current) =>
          previous.lastAction != current.lastAction &&
          current.lastAction != null,
      listener: (context, state) => showChatAction(context, state.lastAction!),
      child: Container(
        padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
        child: LayoutBuilder(builder: (context, constraints) {
          final wide = constraints.maxWidth >= constraints.maxHeight;
          // Wide: cards on the surface. Narrow: the page itself is the card.
          return ColoredBox(
            color: wide
                ? theme.colorScheme.surface
                : theme.scaffoldBackgroundColor,
            child: wide ? _wide() : _narrow(),
          );
        }),
      ),
    );
  }

  Widget _narrow() {
    final id = widget.conversationId;
    final theme = Theme.of(context);
    Widget paint(Widget child) =>
        ColoredBox(color: theme.scaffoldBackgroundColor, child: child);
    Page<void> page(LocalKey key, Widget child) =>
        _ThreadPage(key: key, child: paint(child));

    return NavigatorPopHandler<Object?>(
      onPopWithResult: (_) => _navigatorKey.currentState?.maybePop(),
      child: Navigator(
        key: _navigatorKey,
        observers: [_heroController],
        pages: [
          MaterialPage<void>(
            key: _listPageKey,
            child: paint(Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _shareBanner(),
                Expanded(child: _list()),
              ],
            )),
          ),
          if (widget.isNewChat && id == null)
            page(const ValueKey(_newChatKey), _pane(null)),
          if (id != null) page(ValueKey(id), _pane(id)),
        ],
        onDidRemovePage: (removed) {
          // A user pop (back swipe/button) of what the route still shows.
          // Compare values: `ValueKey<String?>` never equals `ValueKey<String>`.
          final showing =
              widget.conversationId ?? (widget.isNewChat ? _newChatKey : null);
          if (removed.key case ValueKey(:final value) when value == showing) {
            _close();
          }
        },
      ),
    );
  }

  /// The page-colour card the thread draws for itself, for other panes.
  Widget _card(Widget child) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.inline),
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(
              bottom: Radius.circular(AppRadius.screen)),
          child: ColoredBox(
            color: Theme.of(context).scaffoldBackgroundColor,
            child: SizedBox.expand(child: child),
          ),
        ),
      );

  Widget _wide() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _shareBanner(),
        Expanded(
          child: BlocBuilder<ChatListBloc, ChatListState>(
            builder: (context, state) {
              final placeholder = _listPlaceholder(state);
              if (placeholder != null && widget.conversationId == null) {
                return placeholder;
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ChatRail(
                    selectedId: widget.conversationId,
                    currentUserId: _currentUserId,
                    conversations: state.conversations,
                    onConversationTap: (c) => _open(c.id),
                    onNewChat: _newChat,
                  ),
                  Expanded(
                    // Same top gap and corners as the rail beside it.
                    child: Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.inline),
                      child: ClipRRect(
                        borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(AppRadius.sheet)),
                        child: _widePane(),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _widePane() => widget.conversationId == null && !widget.isNewChat
      ? _card(EmptyContent(
          icon: 'assets/icons/empty/ic-chat-active.svg',
          title: 'Select a chat',
          description: 'Pick a conversation, or start a new one.',
          action: FilledButton(
            onPressed: _newChat,
            child: const Text('New chat'),
          ),
        ))
      : _pane(widget.conversationId);

  Widget _shareBanner() {
    return BlocBuilder<ShareCubit, ShareState>(
      builder: (context, share) {
        final payload = share.pending;
        if (share.destination != ShareDestination.chat || payload == null) {
          return const SizedBox.shrink();
        }
        return ChatShareBanner(
          fileCount: payload.files.length,
          onCancel: () => context.read<ShareCubit>().clear(),
        );
      },
    );
  }

  Widget _list() {
    return BlocBuilder<ChatListBloc, ChatListState>(
      builder: (context, state) {
        return _listPlaceholder(state) ??
            ChatNav(
              currentUserId: _currentUserId,
              theme: Theme.of(context),
              conversations: state.conversations,
              onlineParticipants: state.onlineUsers,
              onConversationTap: (c) => _open(c.id),
              onNewChat: _newChat,
            );
      },
    );
  }

  /// Loading or error in place of an empty list, else null. An error with
  /// chats already shown keeps them; the listener toasts it.
  Widget? _listPlaceholder(ChatListState state) {
    if (state.conversations.isNotEmpty) return null;
    if (state.status == ChatListStatus.initial ||
        state.status == ChatListStatus.loading) {
      return const ChatListSkeleton();
    }
    if (state.status == ChatListStatus.error) {
      return EmptyContent(
        icon: 'assets/icons/empty/ic-chat-active.svg',
        title: "Couldn't load chats",
        description: 'Check your connection and try again.',
        action: FilledButton(
          onPressed: () => context
              .read<ChatListBloc>()
              .add(ChatListStarted(userId: _currentUserId)),
          child: const Text('Retry'),
        ),
      );
    }
    return null;
  }
}

/// A thread over the list, as in the reference: the two crossfade in place
/// while the row's avatar and name fly into the header ([ChatHero]). A drag
/// from the left edge scrubs the fade back, like the iOS back swipe.
class _ThreadPage extends Page<void> {
  const _ThreadPage({required super.key, required this.child});

  final Widget child;

  @override
  Route<void> createRoute(BuildContext context) => _ThreadRoute(this);
}

class _ThreadRoute extends PageRoute<void> {
  _ThreadRoute(_ThreadPage page) : super(settings: page);

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  bool get maintainState => true;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 450);

  @override
  Widget buildPage(BuildContext context, Animation<double> animation,
          Animation<double> secondaryAnimation) =>
      (settings as _ThreadPage).child;

  @override
  Widget buildTransitions(BuildContext context, Animation<double> animation,
      Animation<double> secondaryAnimation, Widget child) {
    return FadeTransition(
      // Linear while a finger drives it, so the fade tracks the drag.
      opacity: navigator?.userGestureInProgress ?? false
          ? animation
          : CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
              reverseCurve: Curves.easeInCubic,
            ),
      child: Stack(
        children: [
          child,
          PositionedDirectional(
            start: 0,
            top: 0,
            bottom: 0,
            width: AppSpacing.page,
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onHorizontalDragStart: (_) => _dragStart(),
              onHorizontalDragUpdate: (d) => _dragUpdate(
                  d.primaryDelta! / MediaQuery.sizeOf(context).width),
              onHorizontalDragEnd: (d) => _dragEnd(
                  d.velocity.pixelsPerSecond.dx /
                      MediaQuery.sizeOf(context).width),
              onHorizontalDragCancel: () => _dragEnd(0),
            ),
          ),
        ],
      ),
    );
  }

  bool _dragging = false;

  void _dragStart() {
    if (!isCurrent || navigator!.userGestureInProgress) return;
    _dragging = true;
    navigator!.didStartUserGesture();
  }

  void _dragUpdate(double fraction) {
    if (_dragging) controller!.value -= fraction;
  }

  /// [velocity] is in screen widths per second.
  void _dragEnd(double velocity) {
    if (!_dragging) return;
    _dragging = false;
    final pop = velocity > 1 || (velocity > -1 && controller!.value < 0.5);
    final nav = navigator!;
    if (pop) {
      nav.pop();
    } else {
      controller!.forward();
    }
    // Hand back once the fade settles, as the Cupertino swipe does.
    if (!controller!.isAnimating) return nav.didStopUserGesture();
    var handedBack = false;
    controller!.addStatusListener((status) {
      if (handedBack || status.isAnimating) return;
      handedBack = true;
      nav.didStopUserGesture();
    });
  }
}
