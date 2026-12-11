import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:employeeos/core/index.dart';
import 'package:employeeos/view/chat/domain/index.dart';
import 'package:employeeos/view/chat/presentation/index.dart';

/// One conversation, or a new chat when [conversationId] is null: header,
/// messages and composer.
///
/// This screen talks to the blocs; the widgets it builds only get values
/// and callbacks. Where to go next is the caller's call
/// ([onOpenConversation], [onBack]).
class ChatConversationScreen extends StatelessWidget {
  const ChatConversationScreen({
    super.key,
    required this.conversationId,
    required this.onOpenConversation,
    required this.onBack,
  });

  final String? conversationId;
  final void Function(String id) onOpenConversation;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final userId = context.read<AuthBloc>().state.currentProfile?.id ?? '';
    final id = conversationId;
    final view = _ConversationView(
      currentUserId: userId,
      isNewChat: id == null,
      onOpenConversation: onOpenConversation,
      onBack: onBack,
    );
    if (id == null) {
      return BlocProvider(
        create: (_) => NewChatCubit(
          currentUserId: userId,
          createConversation: sl<CreateConversationUseCase>(),
        ),
        child: view,
      );
    }
    return BlocProvider(
      create: (context) => ChatThreadCubit(
        conversationId: id,
        currentUserId: userId,
        listenToMessages: sl<ListenToMessagesUseCase>(),
        getOlderMessages: sl<GetOlderMessagesUseCase>(),
        refreshMessages: sl<RefreshMessagesUseCase>(),
        sendMessage: sl<SendMessageUseCase>(),
        addReaction: sl<AddReactionUseCase>(),
        markConversationAsRead: sl<MarkConversationAsReadUseCase>(),
        // Show what the list already has while the thread loads.
        initial: context.read<ChatListBloc>().state.byId(id),
      )..start(),
      child: view,
    );
  }
}

class _ConversationView extends StatefulWidget {
  const _ConversationView({
    required this.currentUserId,
    required this.isNewChat,
    required this.onOpenConversation,
    required this.onBack,
  });

  final String currentUserId;
  final bool isNewChat;
  final void Function(String id) onOpenConversation;
  final VoidCallback onBack;

  @override
  State<_ConversationView> createState() => _ConversationViewState();
}

class _ConversationViewState extends State<_ConversationView> {
  final _composer = TextEditingController();
  ChatMessage? _replyMessage;
  SharePayload? _handledShare;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeOpenShare());
  }

  @override
  void dispose() {
    _composer.dispose();
    super.dispose();
  }

  /// Someone to send to: an existing thread, or a picked person.
  bool get _hasTarget =>
      !widget.isNewChat ||
      context.read<NewChatCubit>().state.participant != null;

  // --- Sending ---------------------------------------------------------------

  /// Sends to the thread, or creates the new chat with this first message.
  /// Completes once the request settled.
  Future<void> _send({String? text, List<File>? attachments}) {
    final replyTo = _replyMessage?.dbId;
    setState(() => _replyMessage = null);
    if (widget.isNewChat) {
      return context
          .read<NewChatCubit>()
          .send(text: text, attachments: attachments);
    }
    return context.read<ChatThreadCubit>().send(
          text: text,
          replyTo: replyTo,
          attachments: attachments,
        );
  }

  void _sendMedia(List<MediaPreviewItem> items, String caption,
      {void Function()? onDone}) {
    _send(
      text: caption.isNotEmpty ? caption : null,
      attachments: items.map((item) => File(item.path)).toList(),
    ).whenComplete(() => onDone?.call());
  }

  // --- Attachments -----------------------------------------------------------

  Future<void> _pick(FileType type) async {
    final result =
        await FilePicker.platform.pickFiles(type: type, allowMultiple: true);
    if (result == null) return;
    final items = result.files
        .where((file) => file.path != null)
        .map((file) => MediaPreviewItem(
            path: file.path!, name: file.name, size: file.size))
        .toList();
    if (items.isNotEmpty) _showMediaPreview(items);
  }

  /// Resolves to true when the user tapped send. [onDone] runs once that send
  /// has finished reading the files.
  Future<bool?> _showMediaPreview(List<MediaPreviewItem> mediaItems,
      {void Function()? onDone}) {
    final size = MediaQuery.sizeOf(context);
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? AppPallete.black
          : AppPallete.white,
      isDismissible: true,
      enableDrag: true,
      useSafeArea: true,
      showDragHandle: true,
      constraints: BoxConstraints(
        maxHeight: size.height * 0.85,
        minHeight: size.height * 0.7,
      ),
      builder: (sheetContext) => ChatMediaPreview(
        mediaItems: mediaItems,
        theme: Theme.of(sheetContext),
        onCancel: () => Navigator.of(sheetContext, rootNavigator: true).pop(),
        onSend: (items, caption) {
          Navigator.of(sheetContext, rootNavigator: true).pop(true);
          _sendMedia(items, caption, onDone: onDone);
        },
      ),
    );
  }

  // --- Share -----------------------------------------------------------------

  void _maybeOpenShare() {
    if (!mounted) return;
    final payload = chatShareToOpen(
      context.read<ShareCubit>().state,
      handled: _handledShare,
      hasTarget: _hasTarget,
    );
    if (payload == null) return;
    _handledShare = payload;
    _openShare(payload);
  }

  Future<void> _openShare(SharePayload payload) async {
    final shareCubit = context.read<ShareCubit>();
    // A reply picked before the share must not attach to the shared message.
    setState(() => _replyMessage = null);

    if (payload.files.isEmpty) {
      _composer.text = payload.text ?? '';
      unawaited(shareCubit.clear());
      return;
    }

    final items = payload.files
        .map((f) => MediaPreviewItem(path: f.path, name: f.name, size: f.size))
        .toList();
    items.first.caption = payload.text ?? '';
    final uploaded = Completer<void>();
    final sent = await _showMediaPreview(items, onDone: uploaded.complete);

    // A newer share replaced this one while the preview was open.
    if (shareCubit.state.pending != payload) return;
    // The upload reads the files after the send starts, so only delete them
    // once it is done with them.
    unawaited(shareCubit.clear(after: sent == true ? uploaded.future : null));
  }

  // --- Build -----------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final listeners = widget.isNewChat
        ? [
            BlocListener<NewChatCubit, NewChatState>(
              listenWhen: (p, c) =>
                  p.openConversationId != c.openConversationId &&
                  c.openConversationId != null,
              listener: (_, s) =>
                  widget.onOpenConversation(s.openConversationId!),
            ),
            BlocListener<NewChatCubit, NewChatState>(
              listenWhen: (p, c) => p.participant != c.participant,
              listener: (_, __) => _maybeOpenShare(),
            ),
            BlocListener<NewChatCubit, NewChatState>(
              listenWhen: (p, c) =>
                  p.lastAction != c.lastAction && c.lastAction != null,
              listener: (context, s) => showChatAction(context, s.lastAction!),
            ),
          ]
        : [
            BlocListener<ChatThreadCubit, ChatThreadState>(
              listenWhen: (p, c) =>
                  p.lastAction != c.lastAction && c.lastAction != null,
              listener: (context, s) => showChatAction(context, s.lastAction!),
            ),
          ];

    return MultiBlocListener(
      listeners: listeners,
      child: ColoredBox(
        color: Theme.of(context).colorScheme.surface,
        child: _content(),
      ),
    );
  }

  /// First name of who this chat is with; groups say "everyone".
  String _firstName(Conversation? conversation, Participant? picked) {
    if (conversation?.type == ConversationType.group) return 'everyone';
    final other = picked ?? conversation?.otherThan(widget.currentUserId);
    final name = other?.name.trim() ?? '';
    return name.isEmpty ? 'them' : name.split(' ').first;
  }

  Widget _content() {
    final theme = Theme.of(context);
    final list = context.watch<ChatListBloc>().state;

    Conversation? conversation;
    ChatThreadStatus? threadStatus;
    List<PendingMessage> pending = const [];
    var hasMore = false;
    var loadingOlder = false;
    Participant? picked;
    if (widget.isNewChat) {
      picked = context.watch<NewChatCubit>().state.participant;
    } else {
      final thread = context.watch<ChatThreadCubit>().state;
      conversation = thread.conversation;
      threadStatus = thread.status;
      pending = thread.pending;
      hasMore = thread.hasMore;
      loadingOlder = thread.loadingOlder;
    }

    final status = conversation?.type == ConversationType.oneToOne
        ? conversation?.otherThan(widget.currentUserId)?.status
        : null;

    final open = conversation != null || picked != null;
    final Widget body;
    if (open) {
      body = conversation == null ||
              (conversation.messages.isEmpty && pending.isEmpty)
          ? EmptyContent(
              icon: 'assets/icons/empty/ic-chat-active.svg',
              title: 'Say hi to ${_firstName(conversation, picked)}',
              description: 'Your first message starts the chat.',
            )
          : ChatMessageList(
              participants: conversation.participants,
              messages: conversation.messages.reversed.toList(),
              currentUserId: widget.currentUserId,
              onSwipeMessage: (m) => setState(() => _replyMessage = m),
              onReact: (m, emoji) => context
                  .read<ChatThreadCubit>()
                  .react(messageId: m.dbId, emoji: emoji),
              pending: pending,
              onRetry: (id) => context.read<ChatThreadCubit>().retry(id),
              onDiscard: (id) => context.read<ChatThreadCubit>().discard(id),
              hasMore: hasMore,
              loadingOlder: loadingOlder,
              onLoadOlder: () => context.read<ChatThreadCubit>().loadOlder(),
              theme: theme,
            );
    } else if (threadStatus == ChatThreadStatus.loading) {
      body = const ChatThreadSkeleton();
    } else if (threadStatus == ChatThreadStatus.notFound) {
      body = const EmptyContent(
        icon: 'assets/icons/empty/ic-chat-active.svg',
        title: 'Conversation not found',
        description: 'It may have been deleted, or you were removed.',
      );
    } else if (list.isLoadingUsers) {
      body = const ChatListSkeleton(rows: 4);
    } else if (list.availableUsers.isEmpty) {
      body = const EmptyContent(
        icon: 'assets/icons/empty/ic-chat-active.svg',
        title: 'No one to message yet',
        description: 'People appear here once they join your team.',
      );
    } else {
      body = const EmptyContent(
        icon: 'assets/icons/empty/ic-chat-active.svg',
        title: 'Start a new chat',
        description: 'Search for a person above to message them.',
      );
    }

    // The chat sits in a card that ends in the device's corner radius;
    // the composer sits under it on the surface, like the list's tab bar.
    return Column(
      children: [
        Expanded(
          child: ClipRRect(
            borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(AppRadius.screen)),
            child: ColoredBox(
              color: theme.scaffoldBackgroundColor,
              child: Column(
                children: [
                  ChatAppBar(
                    theme: theme,
                    currentUserId: widget.currentUserId,
                    status: status,
                    conversation: conversation,
                    availableUsers: list.availableUsers,
                    isLoadingUsers: list.isLoadingUsers,
                    onSelectUser: (user) => context
                        .read<NewChatCubit>()
                        .pick(user, list.conversations),
                    onBack: widget.onBack,
                    isNewChat: widget.isNewChat,
                    notFound: threadStatus == ChatThreadStatus.notFound,
                  ),
                  Expanded(child: body),
                ],
              ),
            ),
          ),
        ),
        if (open)
          // The shell's SafeArea pads nothing while the keyboard is up
          // (MediaQuery.padding drops to 0), so lift by the full inset.
          Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: ChatInput(
              theme: theme,
              onSendText: (text) => _send(text: text),
              onPickImage: () => _pick(FileType.image),
              onPickFile: () => _pick(FileType.any),
              onCancelReply: () => setState(() => _replyMessage = null),
              replyMessage: _replyMessage,
              controller: _composer,
              currentUserId: widget.currentUserId,
              participants: conversation?.participants ?? const [],
            ),
          ),
      ],
    );
  }
}
