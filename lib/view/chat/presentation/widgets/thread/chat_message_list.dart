import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'package:employeeos/core/index.dart';
import 'package:employeeos/view/chat/domain/index.dart';
import 'package:employeeos/view/chat/presentation/index.dart';

class ChatMessageList extends StatefulWidget {
  /// Newest first (the list is reversed).
  final List<ChatMessage> messages;
  final String currentUserId;
  final ThemeData theme;
  final void Function(ChatMessage message) onSwipeMessage;
  final void Function(ChatMessage message, String emoji) onReact;
  final List<Participant> participants;

  /// My messages not in [messages] yet, oldest first; shown at the bottom.
  final List<PendingMessage> pending;
  final void Function(String localId) onRetry;
  final void Function(String localId) onDiscard;

  /// Older messages exist than [messages]; [onLoadOlder] is called as the
  /// top comes near.
  final bool hasMore;

  /// An older page is loading; a spinner shows at the top.
  final bool loadingOlder;
  final VoidCallback? onLoadOlder;

  const ChatMessageList({
    super.key,
    required this.messages,
    required this.theme,
    required this.currentUserId,
    required this.onSwipeMessage,
    required this.participants,
    required this.onReact,
    this.pending = const [],
    required this.onRetry,
    required this.onDiscard,
    this.hasMore = false,
    this.loadingOlder = false,
    this.onLoadOlder,
  });

  @override
  _ChatMessageListState createState() => _ChatMessageListState();
}

class _ChatMessageListState extends State<ChatMessageList> {
  final ScrollController _controller = ScrollController();
  final Map<String, String> _imagesUrlsandFileName = {};
  String? _stickyDate;
  bool _showSticky = false;

  /// Messages from others that arrived while scrolled up; shown on the pill.
  int _unseen = 0;

  /// Others' messages that came in while open; they slide in once.
  final _arrivals = <String>{};

  /// How far from the newest message still counts as "at the bottom".
  static const _nearBottom = 120.0;

  bool get _atBottom =>
      !_controller.hasClients || _controller.offset <= _nearBottom;

  /// How far the list is pulled past the newest message, in pixels.
  final _pull = ValueNotifier<double>(0);

  /// How close to the oldest loaded message the next page starts loading.
  static const _loadOlderWithin = 600.0;

  void _maybeLoadOlder() {
    if (!mounted ||
        !widget.hasMore ||
        widget.loadingOlder ||
        widget.onLoadOlder == null ||
        !_controller.hasClients) {
      return;
    }
    // Reversed list: what lies after the viewport is older.
    if (_controller.position.extentAfter < _loadOlderWithin) {
      widget.onLoadOlder!();
    }
  }

  void _onScroll() {
    _maybeLoadOlder();
    if (_unseen > 0 && _atBottom) setState(() => _unseen = 0);
    // Reversed list: pulling up past the newest message goes below 0.
    _pull.value = _controller.hasClients
        ? (-_controller.position.pixels).clamp(0.0, double.infinity)
        : 0;
  }

  void _toBottom() {
    setState(() => _unseen = 0);
    if (!_controller.hasClients) return;
    _controller.animateTo(0,
        duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
  }

  Timer? _fadeTimer;

  /// One key per built message, to find which one is at the top of the
  /// viewport for the sticky date.
  final Map<String, GlobalKey> _itemKeys = {};
  final Map<String, DateTime> _itemDates = {};

  Widget _keyed(ChatMessage msg, Widget child) {
    _itemDates[msg.id] = msg.createdAt;
    return KeyedSubtree(
      key: _itemKeys.putIfAbsent(msg.id, GlobalKey.new),
      child: _arrivals.contains(msg.id) ? _SlideIn(child: child) : child,
    );
  }

  void _getallurls() {
    for (var message in widget.messages) {
      if (message is ImageMessage) {
        _imagesUrlsandFileName[message.url] = message.name;
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onScroll);
    _getallurls();
    if (widget.messages.isNotEmpty) {
      _stickyDate = formatDate(widget.messages.first.createdAt);
    }
    // A short first page may not fill the screen, so nothing scrolls.
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeLoadOlder());
  }

  @override
  void dispose() {
    _controller.dispose();
    _pull.dispose();
    _fadeTimer?.cancel();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant ChatMessageList oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A message can change (e.g. a pending upload gets its url) without the
    // count changing, so refresh on every new list.
    if (oldWidget.messages != widget.messages) {
      _getallurls();
      _noteArrivals(oldWidget.messages);
    }
    if (oldWidget.hasMore != widget.hasMore ||
        oldWidget.loadingOlder != widget.loadingOlder) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _maybeLoadOlder());
    }
  }

  /// New messages while scrolled up: theirs raise the pill, mine (just
  /// sent) bring the thread back down. Never jumps for theirs.
  void _noteArrivals(List<ChatMessage> old) {
    final seen = {for (final m in old) m.id};
    // Older pages land above the oldest one; they are not arrivals.
    final arrived = widget.messages.where((m) =>
        !seen.contains(m.id) &&
        (old.isEmpty || m.createdAt.isAfter(old.last.createdAt)));
    if (old.isNotEmpty) {
      _arrivals.addAll(arrived
          .where((m) => m.authorId != widget.currentUserId)
          .map((m) => m.id));
    }
    if (arrived.isEmpty || old.isEmpty || _atBottom) return;
    if (arrived.any((m) => m.authorId == widget.currentUserId)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _toBottom());
      return;
    }
    _unseen += arrived.length;
  }

  @override
  Widget build(BuildContext context) {
    final byId = {for (final m in widget.messages) m.dbId: m};
    return Stack(
      children: [
        // Under the list: shows only while pulled past the newest message,
        // and goes as the list springs back, like pull to refresh.
        if (widget.pending.isEmpty && _unseen == 0)
          Positioned(
            left: 0,
            right: 0,
            bottom: AppSpacing.section,
            child: _CaughtUp(pull: _pull),
          ),
        NotificationListener<ScrollNotification>(
          onNotification: (notification) {
            if (notification is ScrollUpdateNotification ||
                notification is UserScrollNotification) {
              // Positions are only current once this frame is laid out.
              WidgetsBinding.instance
                  .addPostFrameCallback((_) => _updateSticky());
            }
            return false;
          },
          // Messages fade out as they scroll under the header.
          child: ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (rect) => LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: const [Colors.transparent, Colors.black],
              stops: [0, (AppSpacing.page / rect.height).clamp(0.0, 1.0)],
            ).createShader(rect),
            child: ListView(
              controller: _controller,
              reverse: true,
              // Always bounces, so even a short thread can be pulled.
              physics: const BouncingScrollPhysics(
                  parent: AlwaysScrollableScrollPhysics()),
              padding: const EdgeInsets.all(AppSpacing.section),
              children: [
                // Reversed list: newest pending first, so it sits lowest.
                for (final p in widget.pending.reversed)
                  Column(
                    key: ValueKey(p.localId),
                    children: [
                      // The oldest pending one opens today's day if the
                      // thread hasn't, so the chip doesn't pop in on arrival.
                      if (p == widget.pending.first &&
                          (widget.messages.isEmpty ||
                              !isSameDay(widget.messages.first.createdAt,
                                  DateTime.now())))
                        _DateDivider(label: formatDate(DateTime.now())),
                      ChatPendingBubble(
                        text: p.text,
                        attachments: p.attachments,
                        quote: byId[p.replyTo] == null
                            ? null
                            : ChatReply(
                                repliedMessage: byId[p.replyTo]!,
                                currentUserId: widget.currentUserId,
                                theme: Theme.of(context),
                                participants: widget.participants,
                                maxWidth: MediaQuery.sizeOf(context).width,
                              ),
                        failed: p.failed,
                        onRetry: () => widget.onRetry(p.localId),
                        onDiscard: () => widget.onDiscard(p.localId),
                      ),
                    ],
                  ),
                for (int i = 0; i < widget.messages.length; i++) ...[
                  () {
                    final msg = widget.messages[i];
                    // print(msg.type);
                    final isMe = msg.authorId == widget.currentUserId;

                    // 1. compute exactly as you do for normal items:
                    final bool showDateDivider =
                        i == widget.messages.length - 1 ||
                            !isSameDay(
                              widget.messages[i].createdAt,
                              widget.messages[i + 1].createdAt,
                            );
                    final bool showTimestamp =
                        i == widget.messages.length - 1 ||
                            widget.messages[i].authorId !=
                                widget.messages[i + 1]
                                    .authorId || // Check if the sender changed!
                            !isSameMinute(
                              widget.messages[i].createdAt,
                              widget.messages[i + 1].createdAt,
                            );

                    final repliedMessage = byId[msg.replyTo];

                    // 2. Batch logic
                    if (msg is ImageMessage &&
                        i + 1 < widget.messages.length &&
                        widget.messages[i + 1] is ImageMessage &&
                        widget.messages[i + 1].authorId == msg.authorId &&
                        isSameMinute(
                          msg.createdAt,
                          widget.messages[i + 1].createdAt,
                        )) {
                      // collect batch
                      final batch = <ImageMessage>[msg];
                      int j = i + 1;
                      while (j < widget.messages.length &&
                          widget.messages[j] is ImageMessage &&
                          (widget.messages[j] as ImageMessage).authorId ==
                              msg.authorId &&
                          isSameMinute(
                            msg.createdAt,
                            widget.messages[j].createdAt,
                          )) {
                        batch.add(widget.messages[j] as ImageMessage);
                        j++;
                      }
                      if (batch.length > 2) {
                        // --- FIX START: Recalculate divider for the batch boundary ---
                        final int lastBatchIndex = j - 1;

                        // 1. Calculate the Date Divider (Checks if the DAY changed)
                        final bool batchShowDateDivider =
                            lastBatchIndex == widget.messages.length - 1 ||
                                !isSameDay(
                                  widget.messages[lastBatchIndex].createdAt,
                                  widget.messages[lastBatchIndex + 1].createdAt,
                                );

                        final bool batchShowTimestamp = lastBatchIndex ==
                                widget.messages.length - 1 ||
                            widget.messages[lastBatchIndex].authorId !=
                                widget.messages[lastBatchIndex + 1].authorId ||
                            !isSameMinute(
                              widget.messages[lastBatchIndex].createdAt,
                              widget.messages[lastBatchIndex + 1].createdAt,
                            );

                        i = lastBatchIndex; // skip themskip them

                        return _keyed(
                            msg,
                            Column(
                              children: [
                                if (batchShowDateDivider)
                                  _DateDivider(
                                    label: formatDate(widget
                                        .messages[lastBatchIndex].createdAt),
                                  ),
                                Padding(
                                  padding: const EdgeInsets.only(
                                      top: AppSpacing.section),
                                  child: ChatMessageItem(
                                    participants: widget.participants,
                                    message: batch.first,
                                    isMe: isMe,
                                    currentUserId: widget.currentUserId,
                                    showTimestamp: batchShowTimestamp,
                                    repliedMessage: repliedMessage,
                                    // Collected newest first; show in send order.
                                    batch: batch.reversed.toList(),
                                    onSwipeMessage: widget.onSwipeMessage,
                                    imageUrlsandFileName:
                                        _imagesUrlsandFileName,
                                    handleReaction: (reaction, message) =>
                                        widget.onReact(message, reaction),
                                  ),
                                ),
                              ],
                            ));
                      }
                    }

                    // 3. Fallback to your existing single‐message layout:
                    return _keyed(
                        msg,
                        Column(
                          children: [
                            if (showDateDivider)
                              _DateDivider(label: formatDate(msg.createdAt)),
                            Padding(
                              padding: EdgeInsets.only(
                                top: showTimestamp
                                    ? AppSpacing.section
                                    : AppSpacing.tight,
                              ),
                              child: ChatMessageItem(
                                participants: widget.participants,
                                message: msg,
                                isMe: isMe,
                                currentUserId: widget.currentUserId,
                                showTimestamp: showTimestamp,
                                repliedMessage: repliedMessage,
                                onSwipeMessage: widget.onSwipeMessage,
                                imageUrlsandFileName: _imagesUrlsandFileName,
                                handleReaction: (reaction, message) =>
                                    widget.onReact(message, reaction),
                              ),
                            ),
                          ],
                        ));
                  }(),
                ],
                // Reversed list: last is the top, above the oldest message.
                if (widget.loadingOlder)
                  const Padding(
                    key: ValueKey('loading-older'),
                    padding: EdgeInsets.all(AppSpacing.section),
                    child: Center(
                      child: SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),

        if (_unseen > 0)
          Positioned(
            bottom: AppSpacing.inline,
            left: 0,
            right: 0,
            child: Center(
              child: _NewMessagesPill(count: _unseen, onTap: _toBottom),
            ),
          ),

        // Sticky date header
        if (_stickyDate != null)
          Positioned(
            top: AppSpacing.inline,
            left: 0,
            right: 0,
            child: Center(
              child: AnimatedOpacity(
                opacity: _showSticky ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 300),
                child: _DateChip(label: _stickyDate!),
              ),
            ),
          ),
      ],
    );
  }

  /// Shows the date of the topmost message on screen.
  void _updateSticky() {
    if (!mounted) return;
    final viewport = context.findRenderObject() as RenderBox?;
    if (viewport == null) return;
    DateTime? date;
    var topmost = double.infinity;
    for (final MapEntry(key: id, value: key) in _itemKeys.entries) {
      final box = key.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.attached) continue;
      final top = box.localToGlobal(Offset.zero, ancestor: viewport).dy;
      // Built but scrolled out above the viewport (cache extent).
      if (top + box.size.height <= 0) continue;
      if (top < topmost) {
        topmost = top;
        date = _itemDates[id];
      }
    }
    if (date == null) return;
    final dateStr = formatDate(date);

    if (dateStr != _stickyDate || !_showSticky) {
      setState(() {
        _stickyDate = dateStr;
        _showSticky = true;
      });
    }

    // Fade out after a short delay
    _fadeTimer?.cancel();
    _fadeTimer = Timer(const Duration(milliseconds: 800), () {
      if (mounted) setState(() => _showSticky = false);
    });
  }
}

/// "N new messages ↓": tapping scrolls to the newest message.
class _NewMessagesPill extends StatelessWidget {
  const _NewMessagesPill({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.primary,
      shape: const StadiumBorder(),
      elevation: 2,
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.component,
            vertical: AppSpacing.inline,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                count == 1 ? '1 new message' : '$count new messages',
                style: theme.textTheme.labelLarge
                    ?.copyWith(color: theme.colorScheme.onPrimary),
              ),
              const SizedBox(width: AppSpacing.tight),
              Icon(Icons.arrow_downward,
                  size: AppSizes.iconInText,
                  color: theme.colorScheme.onPrimary),
            ],
          ),
        ),
      ),
    );
  }
}

/// Day separator: a centred date chip between two fading rules.
/// Under the newest message: nothing waits below.
class _CaughtUp extends StatelessWidget {
  const _CaughtUp({required this.pull});

  final ValueListenable<double> pull;

  /// Pull distance at which the hint is fully shown.
  static const _full = 56.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.labelSmall?.copyWith(
      color: theme.disabledColor,
    );
    return ValueListenableBuilder<double>(
      valueListenable: pull,
      builder: (context, pulled, child) {
        final t = (pulled / _full).clamp(0.0, 1.0);
        if (t == 0) return const SizedBox.shrink();
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, (1 - t) * AppSpacing.section),
            child: child,
          ),
        );
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.keyboard_arrow_up,
              size: AppSizes.iconInText, color: theme.disabledColor),
          Text('No new messages', style: style),
        ],
      ),
    );
  }
}

/// Slides a message up into place as it arrives.
class _SlideIn extends StatelessWidget {
  const _SlideIn({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, (1 - t) * AppSpacing.section),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

class _DateDivider extends StatelessWidget {
  const _DateDivider({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final rule = Theme.of(context).dividerColor;
    Widget line(List<Color> colors) => Expanded(
          child: Container(
            height: 1,
            decoration: BoxDecoration(gradient: LinearGradient(colors: colors)),
          ),
        );
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.page),
      child: Row(
        children: [
          line([rule.withAlpha(0), rule.withAlpha(100)]),
          Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: AppSpacing.component),
            child: _DateChip(label: label),
          ),
          line([rule.withAlpha(100), rule.withAlpha(0)]),
        ],
      ),
    );
  }
}

class _DateChip extends StatelessWidget {
  const _DateChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.component,
        vertical: AppSpacing.tight,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(AppRadius.sheet),
      ),
      child: Text(
        label,
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.tertiary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
