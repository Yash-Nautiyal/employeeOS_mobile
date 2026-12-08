import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:employeeos/view/chat/presentation/screens/chat_screen.dart';

/// Every chat location. Routes carry ids only; screens load the rest.
abstract final class ChatPaths {
  static const root = '/app/chat';
  static const newChat = '/app/chat/new';
  static String conversation(String id) => '/app/chat/$id';
}

// One page key for all chat routes: moving between them updates the same
// ChatScreen in place (nothing is pushed or popped on the app navigator),
// so rotation and selection never rebuild the feature from scratch.
const _chatPageKey = ValueKey('chat');

Page<void> _page(ChatScreen screen) =>
    MaterialPage<void>(key: _chatPageKey, child: screen);

final List<RouteBase> chatRoutes = [
  GoRoute(
    path: ChatPaths.root,
    pageBuilder: (context, state) => _page(const ChatScreen()),
  ),
  // Before ':conversationId' so 'new' is never read as an id.
  GoRoute(
    path: ChatPaths.newChat,
    pageBuilder: (context, state) => _page(const ChatScreen(isNewChat: true)),
  ),
  GoRoute(
    path: '${ChatPaths.root}/:conversationId',
    pageBuilder: (context, state) => _page(
      ChatScreen(conversationId: state.pathParameters['conversationId']),
    ),
  ),
];
