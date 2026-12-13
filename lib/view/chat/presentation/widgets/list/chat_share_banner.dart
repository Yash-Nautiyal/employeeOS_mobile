import 'package:flutter/material.dart';

import 'package:employeeos/view/chat/presentation/theme/chat_dimensions.dart';

/// Shown while a share waits for the user to pick a chat.
class ChatShareBanner extends StatelessWidget {
  const ChatShareBanner({
    super.key,
    required this.fileCount,
    required this.onCancel,
  });

  /// Files being shared; 0 means text only.
  final int fileCount;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final what = fileCount == 0
        ? 'this text'
        : '$fileCount ${fileCount == 1 ? 'file' : 'files'}';
    return Container(
      margin: const EdgeInsets.symmetric(
          horizontal: AppSpacing.section, vertical: AppSpacing.inline),
      padding: const EdgeInsets.only(
          left: AppSpacing.section, right: AppSpacing.tight),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Row(
        children: [
          Icon(Icons.ios_share, size: 20, color: theme.colorScheme.primary),
          const SizedBox(width: AppSpacing.component),
          Expanded(
            child: Text('Choose a chat to send $what',
                style: theme.textTheme.bodyMedium),
          ),
          TextButton(onPressed: onCancel, child: const Text('Cancel')),
        ],
      ),
    );
  }
}
