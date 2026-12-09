import 'package:flutter/widgets.dart';

/// Spacing for the whole app, on a 4 pt grid.
///
/// Pick a value by the job it does, not by how big it looks. Two things
/// doing the same job then get the same space on every screen.
abstract final class AppSpacing {
  /// Between pieces that read as one: an icon and its badge, a name and
  /// the line under it.
  static const double tight = 4;

  /// Between items side by side or stacked: an icon and its label, chips,
  /// rows in a list.
  static const double inline = 8;

  /// A component's own padding: inside a tile, button, field or bubble.
  static const double component = 12;

  /// Between sections of a screen, and inside cards, banners and sheets.
  static const double section = 16;

  /// From the screen edge to the content.
  static const double page = 24;
}

/// Ready-made paddings for the common cases.
abstract final class AppInsets {
  /// Left and right of a screen's content.
  static const EdgeInsets page =
      EdgeInsets.symmetric(horizontal: AppSpacing.page);

  /// Inside a card, banner or sheet.
  static const EdgeInsets section = EdgeInsets.all(AppSpacing.section);

  /// Inside a tile, button or field.
  static const EdgeInsets component = EdgeInsets.all(AppSpacing.component);

  /// A list row: component padding sideways, inline padding up and down.
  static const EdgeInsets row = EdgeInsets.symmetric(
      horizontal: AppSpacing.component, vertical: AppSpacing.inline);
}

/// Corner radii for the whole app.
abstract final class AppRadius {
  /// Fields, small chips and thumbnails.
  static const double control = 8;

  /// Cards, tiles and message bubbles.
  static const double card = 16;

  /// Sheets, pills and large panels.
  static const double sheet = 24;

  /// Panels that run to the screen edge and meet the device's corner.
  static const double screen = 40;
}

/// Icon and avatar sizes for the whole app.
abstract final class AppSizes {
  /// A read or sent mark beside a time.
  static const double iconStatus = 12;

  /// An icon set inside a line of text or a small control.
  static const double iconInText = 16;

  /// A standalone icon, as in a tab or a list row.
  static const double icon = 20;

  /// An icon button's glyph.
  static const double iconButton = 24;

  /// A person in a message thread.
  static const double avatarSmall = 32;

  /// A person in a list.
  static const double avatar = 48;

  /// An unread dot.
  static const double dot = 8;

  /// A count badge's smallest width and height.
  static const double badge = 20;

  /// A pill tab or chip's height.
  static const double pill = 40;
}
