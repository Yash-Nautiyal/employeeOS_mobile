import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_chat_bubble/chat_bubble.dart';
import 'package:flutter_svg/svg.dart';
import 'package:shimmer/shimmer.dart';
import 'package:toastification/toastification.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:employeeos/core/index.dart';
import 'package:employeeos/view/chat/domain/index.dart';
import 'package:employeeos/view/chat/presentation/theme/chat_dimensions.dart';
import 'package:employeeos/view/chat/presentation/widgets/media/chat_image_show.dart';

class ChatMessages extends StatelessWidget {
  final ChatMessage message;
  final bool isMe;
  final Color bgColor;
  final Map<String, String> imageUrlsandFileName;
  final List<ImageMessage>?
      batch; // Add this if you want to handle batch messages

  /// Width the message list has to lay out in. Falls back to the screen.
  final double? maxWidth;

  const ChatMessages({
    super.key,
    required this.message,
    required this.isMe,
    required this.bgColor,
    this.imageUrlsandFileName = const {},
    this.batch,
    this.maxWidth,
  });

  @override
  Widget build(BuildContext context) {
    final paneWidth = maxWidth ?? MediaQuery.sizeOf(context).width;
    final isLandscape =
        MediaQuery.of(context).orientation == Orientation.landscape;
    final theme = Theme.of(context);
    if (batch != null && batch!.length > 2) {
      // Handle batch images
      final count = batch!.length;
      final width = isMe
          ? isLandscape
              ? paneWidth * 0.5
              : paneWidth * 0.7
          : paneWidth * 0.6;
      final maxWidth = isMe
          ? isLandscape
              ? 300.0
              : 250.0
          : paneWidth * 0.65;
      // 3-image special layout
      if (count == 3) {
        return Align(
          alignment: isMe ? Alignment.topRight : Alignment.topLeft,
          child: Container(
            height: 200,
            width: width,
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: _withTime(Row(
              children: [
                // FIRST IMAGE (2/3 width)
                Expanded(
                  flex: 2,
                  child: GestureDetector(
                    onTap: () =>
                        Navigator.of(context, rootNavigator: true).push(
                      MaterialPageRoute(
                        builder: (context) => ChatImageShow(
                          imageUrl: batch![0].url,
                          fileName: batch![0].name,
                          imageUrlsandFileName: imageUrlsandFileName,
                          index: imageUrlsandFileName.keys
                              .toList()
                              .indexOf(batch![0].url),
                        ),
                      ),
                    ),
                    child: SizedBox(
                      height: double.infinity,
                      width: double.infinity,
                      child: _buildGridImage(batch![0], context,
                          fillMode: BoxFit.cover),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.tight),
                // SECOND COLUMN (1/3 width)
                Expanded(
                  flex: 1,
                  child: Column(
                    children: [
                      // Top half
                      Expanded(
                        child: GestureDetector(
                          onTap: () =>
                              Navigator.of(context, rootNavigator: true).push(
                            MaterialPageRoute(
                              builder: (context) => ChatImageShow(
                                imageUrl: batch![1].url,
                                fileName: batch![1].name,
                                imageUrlsandFileName: imageUrlsandFileName,
                                index: imageUrlsandFileName.keys
                                    .toList()
                                    .indexOf(batch![1].url),
                              ),
                            ),
                          ),
                          child: SizedBox(
                            height: double.infinity,
                            width: double.infinity,
                            child: _buildGridImage(batch![1], context,
                                fillMode: BoxFit.cover),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.tight),
                      // Bottom half
                      Expanded(
                        child: GestureDetector(
                          onTap: () =>
                              Navigator.of(context, rootNavigator: true).push(
                            MaterialPageRoute(
                              builder: (context) => ChatImageShow(
                                imageUrl: batch![2].url,
                                fileName: batch![2].name,
                                imageUrlsandFileName: imageUrlsandFileName,
                                index: imageUrlsandFileName.keys
                                    .toList()
                                    .indexOf(batch![2].url),
                              ),
                            ),
                          ),
                          child: SizedBox(
                            height: double.infinity,
                            width: double.infinity,
                            child: _buildGridImage(batch![2], context,
                                fillMode: BoxFit.cover),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            )),
          ),
        );
      }
      final display = batch!.take(4).toList();
      return Align(
        alignment: isMe ? Alignment.topRight : Alignment.topLeft,
        child: Container(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: _withTime(GridView.builder(
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 4,
              crossAxisSpacing: 4,
            ),
            itemCount: display.length,
            itemBuilder: (_, idx) {
              final img = display[idx];
              Widget tile = _buildGridImage(img, context);
              if (idx == 3 && count > 4) {
                // overlay +N
                tile = Stack(
                  fit: StackFit.expand,
                  children: [
                    tile,
                    Container(
                      // Same corners as the tile it dims.
                      decoration: BoxDecoration(
                        color: Colors.black45,
                        borderRadius: BorderRadius.circular(AppRadius.card),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        '+${count - 3}',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w900,
                          color: AppPallete.white,
                        ),
                      ),
                    ),
                  ],
                );
              }
              return tile;
            },
          )),
        ),
      );
    }

    switch (message.type) {
      case MessageType.text:
        final m = message as TextMessage;
        final fg = isMe ? AppPallete.grey900 : theme.colorScheme.tertiary;
        // Round on every side but the author's bottom corner.
        const round = Radius.circular(AppRadius.card);
        const tail = Radius.circular(AppSpacing.tight);
        return Align(
          alignment: isMe ? Alignment.topRight : Alignment.topLeft,
          child: Container(
            constraints: BoxConstraints(
              maxWidth: isMe ? paneWidth * 0.75 : paneWidth * 0.7,
            ),
            padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.component, vertical: AppSpacing.inline),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.only(
                topLeft: round,
                topRight: round,
                bottomLeft: isMe ? round : tail,
                bottomRight: isMe ? tail : round,
              ),
            ),
            // The time rides on the last line when it fits, else wraps under.
            child: Wrap(
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.end,
              spacing: AppSpacing.inline,
              children: [
                Text(m.text,
                    style: theme.textTheme.bodyMedium?.copyWith(color: fg)),
                Text(
                  TimeOfDay.fromDateTime(m.createdAt).format(context),
                  style: theme.textTheme.labelSmall
                      ?.copyWith(color: fg.withValues(alpha: 0.6)),
                ),
              ],
            ),
          ),
        );
      case MessageType.image:
        final m = message as ImageMessage;
        return GestureDetector(
          onTap: () {
            Navigator.of(context, rootNavigator: true).push(
              MaterialPageRoute(
                builder: (context) => ChatImageShow(
                  imageUrl: m.url,
                  fileName: m.name,
                  imageUrlsandFileName: imageUrlsandFileName,
                  index: imageUrlsandFileName.keys.toList().indexOf(m.url),
                ),
              ),
            );
          },
          child: Align(
            alignment: isMe ? Alignment.topRight : Alignment.topLeft,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.card),
              child: Stack(
                children: [
                  Container(
                    width: isMe ? paneWidth * 0.7 : paneWidth * 0.65,
                    constraints: BoxConstraints(
                        maxWidth: isMe ? 300 : 260, maxHeight: 200),
                    child: m.url.startsWith('http')
                        ? CachedNetworkImage(
                            imageUrl: m.url,
                            fit: BoxFit.cover,
                            errorWidget: (context, error, stackTrace) {
                              return const Icon(
                                Icons.error,
                                color: AppPallete.errorMain,
                                size: 50,
                              );
                            },
                            placeholder: (context, url) {
                              return Shimmer.fromColors(
                                enabled: true,
                                baseColor: AppPallete.grey400.withOpacity(0.5),
                                highlightColor:
                                    AppPallete.grey400.withOpacity(0.2),
                                child: Container(
                                  width:
                                      isMe ? paneWidth * 0.7 : paneWidth * .65,
                                  height: 100,
                                  decoration: BoxDecoration(
                                    color: AppPallete.grey400.withOpacity(0.3),
                                    borderRadius:
                                        BorderRadius.circular(AppRadius.card),
                                  ),
                                ),
                              );
                            },
                          )
                        : Image.file(File(m.url), fit: BoxFit.cover),
                  ),
                  Positioned(
                    right: AppSpacing.inline,
                    bottom: AppSpacing.inline,
                    child: ChatTimeChip(time: m.createdAt),
                  ),
                ],
              ),
            ),
          ),
        );
      case MessageType.file:
        final m = message as FileMessage;
        final iconPath = getFileIcon(m.fileType);
        final fileSize = formatFileSize(m.size);
        return GestureDetector(
          onTap: () => _openFile(context, m.url),
          child: Align(
            alignment: isMe ? Alignment.topRight : Alignment.topLeft,
            child: Container(
              constraints: BoxConstraints(
                maxWidth: isMe ? paneWidth * 0.7 : paneWidth * 0.6,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.inline),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainer,
                      borderRadius: BorderRadius.circular(AppRadius.control),
                    ),
                    child: SvgPicture.asset(iconPath, width: 24, height: 24),
                  ),
                  const SizedBox(width: AppSpacing.inline),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          m.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall,
                        ),
                        const SizedBox(height: AppSpacing.tight),
                        Text(fileSize, style: theme.textTheme.bodySmall),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      case MessageType.system:
        final m = message as SystemMessage;
        return Center(
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: AppSpacing.inline),
            padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.component, vertical: AppSpacing.tight),
            decoration: BoxDecoration(
              color: theme.scaffoldBackgroundColor,
              borderRadius: BorderRadius.circular(AppRadius.card),
            ),
            child: Text(
              m.text,
              style: theme.textTheme.bodySmall,
            ),
          ),
        );
      default:
        return ChatBubble(
          clipper: ChatBubbleClipper5(
              type: isMe ? BubbleType.sendBubble : BubbleType.receiverBubble),
          backGroundColor: bgColor,
          alignment: isMe ? Alignment.topRight : Alignment.topLeft,
          elevation: 0,
          child: Text(
            'Unsupported message',
            style: theme.textTheme.bodySmall
                ?.copyWith(color: AppPallete.errorMain),
          ),
        );
    }
  }

  /// An album's send time over its bottom corner, as on a single photo.
  Widget _withTime(Widget album) => Stack(
        // The album keeps the size it was given; the chip rides on top.
        fit: StackFit.passthrough,
        children: [
          album,
          Positioned(
            right: AppSpacing.inline,
            bottom: AppSpacing.inline,
            child: ChatTimeChip(time: batch!.last.createdAt),
          ),
        ],
      );

  Widget _buildGridImage(ImageMessage img, BuildContext context,
      {BoxFit fillMode = BoxFit.cover}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: GestureDetector(
        onTap: () {
          Navigator.of(context, rootNavigator: true).push(
            MaterialPageRoute(
              builder: (context) => ChatImageShow(
                imageUrl: img.url,
                fileName: img.name,
                imageUrlsandFileName: imageUrlsandFileName,
                index: imageUrlsandFileName.keys.toList().indexOf(img.url),
              ),
            ),
          );
        },
        child: img.url.startsWith('http')
            ? CachedNetworkImage(
                imageUrl: img.url,
                fit: fillMode,
                errorWidget: (context, error, stackTrace) {
                  return const Icon(
                    Icons.error,
                    color: AppPallete.errorMain,
                    size: 50,
                  );
                },
                placeholder: (context, progress) {
                  return Shimmer.fromColors(
                    enabled: true,
                    baseColor: AppPallete.grey400.withOpacity(0.5),
                    highlightColor: AppPallete.grey400.withOpacity(0.2),
                    child: Container(
                      width: 100,
                      height: 80,
                      decoration: BoxDecoration(
                        color: AppPallete.grey400.withOpacity(0.3),
                        borderRadius: BorderRadius.circular(AppRadius.card),
                      ),
                    ),
                  );
                },
              )
            : Image.file(File(img.url), fit: BoxFit.cover),
      ),
    );
  }
}

/// Opens a file attachment in the in-app browser, which previews PDFs, docs
/// and images and offers share/save. Says so if it can't.
Future<void> _openFile(BuildContext context, String url) async {
  final uri = Uri.tryParse(url);
  final opened = uri != null &&
      await launchUrl(uri, mode: LaunchMode.inAppBrowserView)
          .catchError((_) => false);
  if (!opened && context.mounted) {
    showCustomToast(
      context: context,
      title: 'Error',
      description: "Couldn't open this file.",
      type: ToastificationType.error,
    );
  }
}

/// Send time over an image: a dark pill so it reads on any photo.
class ChatTimeChip extends StatelessWidget {
  const ChatTimeChip({super.key, required this.time});

  final DateTime time;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(AppRadius.control),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.inline, vertical: AppSpacing.tight / 2),
        child: Text(
          TimeOfDay.fromDateTime(time).format(context),
          style: Theme.of(context)
              .textTheme
              .labelSmall
              ?.copyWith(color: Colors.white),
        ),
      ),
    );
  }
}
