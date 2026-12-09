import 'package:flutter/widgets.dart';

import 'package:employeeos/core/theme/app_spacing.dart';

export 'package:employeeos/core/theme/app_spacing.dart';

/// Sizes only chat uses, built from the app-wide tokens.
///
/// Spacing, radii and icon sizes come from [AppSpacing], [AppRadius] and
/// [AppSizes]; this file holds what has no meaning outside chat.
abstract final class ChatDimensions {
  // Conversation tile.
  static const double avatarRadius = AppSizes.avatar / 2;
  static const double statusBadgeSize = 14;
  static const EdgeInsets tilePadding = AppInsets.row;
  static const EdgeInsets compactTilePadding = EdgeInsets.all(AppSpacing.tight);

  // Landscape rail.
  static const double railCollapsedWidth =
      avatarRadius * 2 + AppSpacing.tight * 2 + AppSpacing.inline * 2;
  static const double railHeaderHeight =
      avatarRadius * 2 + AppSpacing.tight * 2;
  static const double railExpandedWidth = 320;
  // No start margin: the shell's landscape safe area is already the gap
  // to the screen edge, the same as the card's on the other side.
  static const EdgeInsetsDirectional railMargin =
      EdgeInsetsDirectional.fromSTEB(
          0, AppSpacing.inline, AppSpacing.inline, AppSpacing.inline);
  static const EdgeInsets railPadding = EdgeInsets.all(AppSpacing.inline);
}
