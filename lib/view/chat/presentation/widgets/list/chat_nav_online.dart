import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import 'package:employeeos/view/chat/domain/index.dart';
import 'package:employeeos/view/chat/presentation/theme/chat_dimensions.dart';

class ChatNavOnline extends StatelessWidget {
  final ThemeData theme;
  final List<Participant> onlineParticipants;

  const ChatNavOnline(
      {super.key, required this.theme, required this.onlineParticipants});

  @override
  Widget build(BuildContext context) {
    const avatarSize = ChatDimensions.avatarRadius * 2;
    const itemWidth = avatarSize + AppSpacing.section;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
          child: Text('Online', style: theme.textTheme.labelLarge),
        ),
        const SizedBox(height: AppSpacing.inline),
        Expanded(
          child: ListView.separated(
            itemCount: onlineParticipants.length,
            // Item is wider than its avatar; pull it in so the avatar
            // lines up with the label and the list below.
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.page - AppSpacing.inline,
            ),
            scrollDirection: Axis.horizontal,
            separatorBuilder: (_, __) =>
                const SizedBox(width: AppSpacing.tight),
            itemBuilder: (context, index) {
              final participant = onlineParticipants[index];
              return SizedBox(
                width: itemWidth,
                child: Column(
                  children: [
                    SizedBox.square(
                      dimension: avatarSize,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          CircleAvatar(
                            radius: ChatDimensions.avatarRadius,
                            backgroundImage: CachedNetworkImageProvider(
                                participant.avatarUrl),
                          ),
                          Positioned(
                            right: 0,
                            bottom: 0,
                            child: participant.status.statusBadge(theme),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.tight),
                    Text(
                      participant.name.split(' ').first,
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.tertiary,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
