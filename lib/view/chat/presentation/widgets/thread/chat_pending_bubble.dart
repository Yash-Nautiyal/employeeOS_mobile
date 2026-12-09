import 'dart:io';

import 'package:flutter/material.dart';
import 'package:mime/mime.dart';

import 'package:employeeos/core/index.dart';
import 'package:employeeos/view/chat/domain/index.dart';
import 'package:employeeos/view/chat/presentation/theme/chat_dimensions.dart';
import 'package:employeeos/view/chat/presentation/widgets/thread/chat_messages.dart';

/// A message of mine the thread doesn't show yet: faded with a clock while
/// sending, or marked "Not sent" with Retry and Delete.
class ChatPendingBubble extends StatelessWidget {
  const ChatPendingBubble({
    super.key,
    this.text,
    this.attachments = const [],
    this.quote,
    required this.failed,
    required this.onRetry,
    required this.onDiscard,
  });

  final String? text;
  final List<File> attachments;

  /// The message this replies to, drawn as the thread will draw it.
  final Widget? quote;
  final bool failed;
  final VoidCallback onRetry;
  final VoidCallback onDiscard;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final paneWidth = MediaQuery.sizeOf(context).width;
    // Photos show as the album they'll become; other files by name.
    bool isImage(File f) =>
        (lookupMimeType(f.path) ?? '').startsWith('image/') &&
        !f.path.toLowerCase().endsWith('.svg');
    final images = [
      for (final (i, f) in attachments.where(isImage).indexed)
        ImageMessage(
          id: 'pending-$i',
          authorId: '',
          createdAt: DateTime.now(),
          url: f.path,
          name: f.path.split('/').last,
          size: 0,
        ),
    ];
    final files = attachments.where((f) => !isImage(f));
    final body = [
      for (final f in files) f.path.split('/').last,
      if (text != null && text!.isNotEmpty) text!,
    ].join('\n');
    Widget photo(ImageMessage m, {List<ImageMessage>? batch}) => ChatMessages(
          message: m,
          isMe: true,
          bgColor: theme.colorScheme.primaryContainer,
          maxWidth: paneWidth,
          batch: batch,
        );
    final statusStyle = theme.textTheme.bodySmall?.copyWith(
      color: failed ? theme.colorScheme.error : theme.disabledColor,
    );

    // Rises out of the composer as it's sent.
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
            offset: Offset(0, (1 - t) * AppSpacing.page), child: child),
      ),
      child: Padding(
        padding: const EdgeInsets.only(top: AppSpacing.tight),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (quote != null) quote!,
            // Same album rule as the thread: three or more group up.
            if (images.length > 2)
              Opacity(
                  opacity: failed ? 1 : 0.6,
                  child: photo(images.first, batch: images))
            else
              for (final m in images)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.tight),
                  child: Opacity(opacity: failed ? 1 : 0.6, child: photo(m)),
                ),
            if (body.isNotEmpty)
              Opacity(
                opacity: failed ? 1 : 0.6,
                child: Container(
                  constraints: BoxConstraints(maxWidth: paneWidth * 0.75),
                  padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.component,
                      vertical: AppSpacing.inline),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(AppRadius.card),
                      topRight: Radius.circular(AppRadius.card),
                      bottomLeft: Radius.circular(AppRadius.card),
                      bottomRight: Radius.circular(AppSpacing.tight),
                    ),
                  ),
                  child: Text(
                    body,
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(color: AppPallete.grey900),
                  ),
                ),
              ),
            const SizedBox(height: AppSpacing.tight),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: failed
                  ? [
                      Icon(Icons.error_outline,
                          size: AppSizes.iconInText,
                          color: theme.colorScheme.error),
                      const SizedBox(width: AppSpacing.tight),
                      Text('Not sent', style: statusStyle),
                      _action(theme, 'Retry', onRetry),
                      _action(theme, 'Delete', onDiscard),
                    ]
                  : [
                      Icon(Icons.schedule,
                          size: AppSizes.iconStatus,
                          color: theme.disabledColor),
                      const SizedBox(width: AppSpacing.tight),
                      Text('Sending…', style: statusStyle),
                    ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _action(ThemeData theme, String label, VoidCallback onTap) {
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.inline),
        minimumSize: const Size(0, 32),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      child: Text(label),
    );
  }
}
