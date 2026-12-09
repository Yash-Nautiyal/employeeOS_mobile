import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';

import 'package:employeeos/core/index.dart';
import 'package:employeeos/view/chat/domain/index.dart';
import 'package:employeeos/view/chat/presentation/theme/chat_dimensions.dart';
import 'package:employeeos/view/chat/presentation/widgets/thread/chat_reply.dart';

/// The message composer: reply preview, a text field with an attach menu,
/// and a send button that shows once there is text.
class ChatInput extends StatefulWidget {
  final ThemeData theme;
  final void Function(String text) onSendText;
  final String currentUserId;
  final VoidCallback onPickImage;
  final VoidCallback onPickFile;
  final ChatMessage? replyMessage;
  final VoidCallback onCancelReply;
  final List<Participant> participants;

  /// Lets the parent prefill the composer (e.g. shared text).
  final TextEditingController? controller;

  const ChatInput({
    super.key,
    required this.theme,
    required this.onSendText,
    required this.onPickImage,
    required this.onPickFile,
    required this.currentUserId,
    this.replyMessage,
    required this.onCancelReply,
    required this.participants,
    this.controller,
  });

  @override
  State<ChatInput> createState() => _ChatInputState();
}

class _ChatInputState extends State<ChatInput> {
  late final TextEditingController _controller =
      widget.controller ?? TextEditingController();
  final _attachKey = GlobalKey();
  final _attachLink = LayerLink();
  final _attachPopup = ResponsivePopupController();

  @override
  void dispose() {
    _attachPopup.hide();
    if (widget.controller == null) _controller.dispose();
    super.dispose();
  }

  void _send() {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    widget.onSendText(text);
    _controller.clear();
  }

  void _attach(VoidCallback pick) {
    _attachPopup.hide();
    pick();
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final reply = widget.replyMessage;

    // Sits on the surface under the chat card; the field is a pill in the
    // page colour, the same step the list's tab pill takes.
    // The attach button's 48 pt tap box already insets its glyph by
    // component, so start at 0: glyph and field end sit component in.
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
          0, AppSpacing.inline, AppSpacing.component, AppSpacing.inline),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (reply != null)
            Padding(
              // In line with the attach glyph, which sits component in.
              padding: const EdgeInsetsDirectional.only(
                  start: AppSpacing.component, bottom: AppSpacing.inline),
              child: _replyPreview(reply),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              // The theme caps icon buttons at 35 pt; a centred 48 pt box
              // lines the glyph up with the field and puts it component in.
              SizedBox.square(
                dimension: 48,
                child: Center(child: _attachMenu()),
              ),
              const SizedBox(width: AppSpacing.tight),
              Expanded(
                // Same input theme as the app's other fields, with
                // symmetric padding and the icon buttons' 48 pt height.
                child: TextField(
                  controller: _controller,
                  keyboardType: TextInputType.multiline,
                  textCapitalization: TextCapitalization.sentences,
                  minLines: 1,
                  maxLines: 4,
                  // Unfocus the field itself: unfocusing the scope keeps the field
                  // as its remembered child, and it grabs the keyboard again.
                  onTapOutside: (_) =>
                      FocusManager.instance.primaryFocus?.unfocus(),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontSize: 16,
                    color: theme.colorScheme.tertiary,
                  ),
                  decoration: chatPillDecoration(theme, 'Type a message'),
                ),
              ),
              _sendButton(),
            ],
          ),
        ],
      ),
    );
  }

  Widget _replyPreview(ChatMessage reply) {
    final theme = widget.theme;
    return Badge(
      padding: const EdgeInsets.all(AppSpacing.tight),
      offset: const Offset(-AppSpacing.tight, AppSpacing.tight),
      backgroundColor: theme.scaffoldBackgroundColor,
      label: InkWell(
        onTap: widget.onCancelReply,
        customBorder: const CircleBorder(),
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.tight),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainer,
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.close,
            color: theme.colorScheme.tertiary,
            size: AppSizes.iconInText,
          ),
        ),
      ),
      child: ChatReply(
        currentUserId: widget.currentUserId,
        repliedMessage: reply,
        theme: theme,
        preview: true,
        participants: widget.participants,
      ),
    );
  }

  Widget _attachMenu() {
    return TextFieldTapRegion(
        child: Popup(
      popupAnchorKey: _attachKey,
      layerLink: _attachLink,
      popupController: _attachPopup,
      preferredPosition: PopupPreferredPosition.top,
      icon: SvgPicture.asset(
        'assets/icons/common/solid/ic-eva_attach-2-fill.svg',
        width: 24,
        colorFilter: ColorFilter.mode(
          widget.theme.disabledColor,
          BlendMode.srcIn,
        ),
      ),
      items: [
        Padding(
          padding: const EdgeInsets.all(AppSpacing.tight),
          child: ResponsivePopupItem(
            svgIcon: 'assets/icons/common/solid/ic-solar_gallery-add-bold.svg',
            title: 'Photo',
            onTap: () => _attach(widget.onPickImage),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(AppSpacing.tight),
          child: ResponsivePopupItem(
            svgIcon: 'assets/icons/common/solid/ic-solar_file-text-bold.svg',
            title: 'File',
            onTap: () => _attach(widget.onPickFile),
          ),
        ),
      ],
    ));
  }

  /// Only there once the field has text. Counts as part of the field for
  /// taps, so sending keeps the keyboard open.
  Widget _sendButton() {
    final theme = widget.theme;
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: _controller,
      builder: (context, value, _) {
        final canSend = value.text.trim().isNotEmpty;
        return AnimatedSize(
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOut,
          child: canSend
              ? TextFieldTapRegion(
                  child: Padding(
                    padding: const EdgeInsets.only(left: AppSpacing.inline),
                    child: IconButton.filled(
                      onPressed: _send,
                      tooltip: 'Send',
                      style: IconButton.styleFrom(
                        backgroundColor: theme.colorScheme.primary,
                        fixedSize: const Size.square(48),
                      ),
                      icon: SvgPicture.asset(
                        'assets/icons/common/solid/ic-solar-plain-bold.svg',
                        width: 20,
                        colorFilter: ColorFilter.mode(
                          theme.colorScheme.onPrimary,
                          BlendMode.srcIn,
                        ),
                      ),
                    ),
                  ),
                )
              : const SizedBox.shrink(),
        );
      },
    );
  }
}

/// The composer's pill field; the media preview's caption uses it too.
InputDecoration chatPillDecoration(ThemeData theme, String hint) {
  final pill = OutlineInputBorder(
    borderRadius: BorderRadius.circular(AppRadius.sheet),
    borderSide: BorderSide.none,
  );
  return InputDecoration(
    hintText: hint,
    hintStyle: theme.textTheme.bodyMedium,
    isDense: true,
    filled: true,
    fillColor: theme.scaffoldBackgroundColor,
    border: pill,
    enabledBorder: pill,
    focusedBorder: pill,
    constraints: const BoxConstraints(minHeight: 48),
    contentPadding: const EdgeInsets.all(AppSpacing.component),
  );
}
