import 'package:flutter/material.dart';

/// Shared elements of the list-to-thread switch: a direct chat's avatar and
/// name fly from the tapped row into the thread header.
abstract final class ChatHero {
  static Object avatar(String conversationId) =>
      ('chat-avatar', conversationId);
  static Object name(String conversationId) => ('chat-name', conversationId);

  /// Scales the name between row and header size instead of reflowing it.
  static Widget nameShuttle(
    BuildContext context,
    Animation<double> animation,
    HeroFlightDirection direction,
    BuildContext fromContext,
    BuildContext toContext,
  ) {
    final hero =
        (direction == HeroFlightDirection.push ? toContext : fromContext).widget
            as Hero;
    return Material(
      type: MaterialType.transparency,
      child: FittedBox(alignment: Alignment.centerLeft, child: hero.child),
    );
  }
}
