import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:employeeos/core/index.dart';

/// Files waiting to be attached to a Kanban task, or null when no Kanban share
/// is pending.
List<SharedItem>? kanbanShareFiles(ShareState state) {
  final files = state.pending?.files;
  if (state.destination != ShareDestination.kanban) return null;
  if (files == null || files.isEmpty) return null;
  return files;
}

String kanbanShareFileCount(int count) =>
    '$count ${count == 1 ? 'file' : 'files'}';

/// "Pick a task to attach N files" strip shown on the board.
class KanbanShareBanner extends StatelessWidget {
  const KanbanShareBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final files = kanbanShareFiles(context.watch<ShareCubit>().state);
    if (files == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(right: 16, top: 8, bottom: 8),
      padding: const EdgeInsets.only(left: 12),
      decoration: BoxDecoration(
        color: theme.colorScheme.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: theme.colorScheme.primary.withValues(alpha: 0.3),
        ),
      ),
      child: Row(
        children: [
          Icon(Icons.attach_file, size: 18, color: theme.colorScheme.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Pick a task to attach ${kanbanShareFileCount(files.length)}',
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
  }
}
