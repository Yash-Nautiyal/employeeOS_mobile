import 'package:flutter/material.dart';

import 'package:employeeos/core/index.dart';
import 'package:employeeos/view/chat/domain/index.dart';
import 'package:employeeos/view/chat/presentation/index.dart';

class ChatNav extends StatefulWidget {
  final ThemeData theme;
  final String currentUserId;
  final List<Conversation> conversations;
  final VoidCallback onNewChat;
  final List<Participant> onlineParticipants;

  final void Function(Conversation) onConversationTap;
  const ChatNav({
    super.key,
    required this.theme,
    required this.conversations,
    required this.onConversationTap,
    required this.currentUserId,
    required this.onNewChat,
    required this.onlineParticipants,
  });

  @override
  State<ChatNav> createState() => _ChatNavState();
}

class _ChatNavState extends State<ChatNav>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late AnimationController _searchController;
  final FocusNode _searchFocusNode = FocusNode();
  final scrollController = ScrollController();
  final controller = TextEditingController();

  /// 0 with the online strip open, 1 once it has scrolled away.
  final _collapse = ValueNotifier<double>(0);
  bool _isSearchExpanded = false;
  bool _keyboardOpen = false;
  ChatListTab _tab = ChatListTab.all;

  static const double _onlineHeight = 110;

  @override
  void initState() {
    super.initState();
    _searchController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    scrollController.addListener(() => _collapse.value =
        (scrollController.offset / _onlineHeight).clamp(0.0, 1.0));
    WidgetsBinding.instance.addObserver(this);
  }

  // Read the window, not MediaQuery: a Scaffold above strips the inset.
  @override
  void didChangeMetrics() {
    final open = View.of(context).viewInsets.bottom > 0;
    if (open != _keyboardOpen) setState(() => _keyboardOpen = open);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _searchController.dispose();
    _searchFocusNode.dispose();
    scrollController.dispose();
    controller.dispose();
    _collapse.dispose();
    super.dispose();
  }

  void _toggleSearch() {
    setState(() {
      _isSearchExpanded = true;
      _searchController.forward();
      _searchFocusNode.requestFocus();
    });
  }

  void _closeAllFields() {
    if (_isSearchExpanded) {
      _searchController.reverse();
      controller.clear();
    }
    setState(() {
      _isSearchExpanded = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;

    return ColoredBox(
      color: theme.colorScheme.surface,
      child: Column(
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(AppRadius.screen)),
              child: ColoredBox(
                color: theme.scaffoldBackgroundColor,
                child: Column(
                  children: [
                    ChatNavHeader(
                      theme: theme,
                      toggleSearch: _toggleSearch,
                      isSearchExpanded: _isSearchExpanded,
                      closeAllFields: _closeAllFields,
                      currentUserId: widget.currentUserId,
                      controller: controller,
                      onNewChat: widget.onNewChat,
                      collapse: _collapse,
                    ),
                    Expanded(child: _scroll(theme)),
                  ],
                ),
              ),
            ),
          ),
          // Typing in search: give the keyboard the room, not the bar.
          if (!_keyboardOpen)
            SafeArea(
              top: false,
              bottom: false,
              child: ChatCategoryBar(
                selected: _tab,
                unreadChats:
                    widget.conversations.where((c) => c.unreadCount > 0).length,
                onSelected: (tab) {
                  if (tab == _tab) return;
                  setState(() => _tab = tab);
                },
              ),
            ),
        ],
      ),
    );
  }

  // A list that fits on screen doesn't scroll, so the online strip stays.
  Widget _scroll(ThemeData theme) {
    return NotificationListener<ScrollEndNotification>(
      onNotification: (_) {
        _snapAppbar();
        return false;
      },
      child: CustomScrollView(
        physics: const ClampingScrollPhysics(),
        controller: scrollController,
        slivers: [
          // No one online: no strip, rather than an empty label.
          if (widget.onlineParticipants.isNotEmpty)
            SliverAppBar(
              primary: false,
              automaticallyImplyLeading: false,
              expandedHeight: _onlineHeight,
              toolbarHeight: 0,
              collapsedHeight: 0,
              backgroundColor: Colors.transparent,
              surfaceTintColor: Colors.transparent,
              scrolledUnderElevation: 0,
              elevation: 0,
              pinned: true,
              flexibleSpace: FlexibleSpaceBar(
                background: ChatNavOnline(
                  theme: theme,
                  onlineParticipants: widget.onlineParticipants,
                ),
              ),
            ),
          SliverFillRemaining(
            hasScrollBody: false,
            // Component here plus the tile's component lines rows up with the
            // title's page inset.
            child: Padding(
              padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.component,
                  vertical: AppSpacing.inline),
              // Re-filter as the search text changes; fade between tabs.
              child: ListenableBuilder(
                listenable: controller,
                builder: (context, _) => AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  layoutBuilder: (current, previous) => Stack(
                    alignment: Alignment.topCenter,
                    children: [...previous, if (current != null) current],
                  ),
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween(
                        begin: const Offset(0, 0.02),
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    ),
                  ),
                  child: KeyedSubtree(
                    key: ValueKey(_tab),
                    child: _results(),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _results() {
    final tab = _tab;
    final query = controller.text.trim();
    final items = sortByActivity(filterConversations(
      widget.conversations,
      currentUserId: widget.currentUserId,
      tab: tab,
      query: query,
    ));
    if (items.isNotEmpty) {
      return ChatNavItem(
        currentUserId: widget.currentUserId,
        theme: widget.theme,
        onConversationTap: widget.onConversationTap,
        items: items,
      );
    }
    if (widget.conversations.isEmpty) {
      return EmptyContent(
        icon: 'assets/icons/empty/ic-chat-active.svg',
        title: 'No chats yet',
        description: 'Start a conversation with someone on your team.',
        action: FilledButton(
          onPressed: widget.onNewChat,
          child: const Text('New chat'),
        ),
      );
    }
    return EmptyContent(
      icon: 'assets/icons/empty/ic-chat-active.svg',
      title: query.isNotEmpty
          ? "No chats match '$query'"
          : switch (tab) {
              ChatListTab.unread => 'All caught up',
              ChatListTab.groups => 'No group chats',
              _ => 'No chats here',
            },
      description: query.isNotEmpty
          ? 'Try another name or word.'
          : tab == ChatListTab.unread
              ? 'You have no unread messages.'
              : null,
    );
  }

  /// Settles a half-collapsed online strip open or shut.
  void _snapAppbar() {
    if (widget.onlineParticipants.isEmpty) return;
    final offset = scrollController.offset;
    if (offset <= 0 || offset >= _onlineHeight) return;
    final open = offset < _onlineHeight / 2;
    // A list only a little taller than the screen can't scroll the full strip.
    final target = open
        ? 0.0
        : _onlineHeight.clamp(0.0, scrollController.position.maxScrollExtent);
    Future.microtask(() => scrollController.animateTo(
          target,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeInOut,
        ));
  }
}
