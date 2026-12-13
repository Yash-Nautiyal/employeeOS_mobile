import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

import 'package:employeeos/core/index.dart';
import 'package:employeeos/view/chat/presentation/theme/chat_dimensions.dart';

/// Placeholder rows shaped like conversation tiles, shown while the list
/// first loads.
class ChatListSkeleton extends StatelessWidget {
  const ChatListSkeleton({super.key, this.rows = 6});

  final int rows;

  @override
  Widget build(BuildContext context) {
    return _Shimmer(
      child: ListView.builder(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.inline),
        itemCount: rows,
        itemBuilder: (_, i) => Padding(
          padding: ChatDimensions.tilePadding,
          child: Row(
            children: [
              const CircleAvatar(radius: ChatDimensions.avatarRadius),
              const SizedBox(width: AppSpacing.component),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _bar(widthFactor: 0.4),
                    const SizedBox(height: AppSpacing.inline),
                    _bar(widthFactor: i.isEven ? 0.8 : 0.6),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Placeholder bubbles, alternating sides, shown while a thread loads.
class ChatThreadSkeleton extends StatelessWidget {
  const ChatThreadSkeleton({super.key});

  static const _widths = [0.55, 0.35, 0.65, 0.45, 0.3, 0.5];

  @override
  Widget build(BuildContext context) {
    return _Shimmer(
      child: ListView.builder(
        physics: const NeverScrollableScrollPhysics(),
        reverse: true,
        padding: const EdgeInsets.all(AppSpacing.section),
        itemCount: _widths.length,
        itemBuilder: (_, i) => Padding(
          padding: const EdgeInsets.only(top: AppSpacing.component),
          child: Align(
            alignment: i.isEven ? Alignment.centerRight : Alignment.centerLeft,
            child: _bar(
              widthFactor: _widths[i],
              height: 40,
              radius: AppRadius.card,
            ),
          ),
        ),
      ),
    );
  }
}

Widget _bar({
  required double widthFactor,
  double height = 12,
  double radius = AppRadius.control,
}) =>
    FractionallySizedBox(
      widthFactor: widthFactor,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(radius),
        ),
      ),
    );

class _Shimmer extends StatelessWidget {
  const _Shimmer({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Shimmer.fromColors(
      baseColor: AppPallete.grey400.withValues(alpha: 0.25),
      highlightColor: AppPallete.grey400.withValues(alpha: 0.1),
      child: child,
    );
  }
}
