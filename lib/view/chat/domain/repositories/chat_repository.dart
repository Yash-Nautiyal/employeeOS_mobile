import 'dart:io';

import 'package:dartz/dartz.dart';

import 'package:employeeos/core/error/index.dart';
import 'package:employeeos/view/chat/domain/index.dart';

abstract class ChatRepository {
  /// Fetches the initial list of conversations
  Future<Either<Failure, List<Conversation>>> getConversations(String userId);

  /// Streams real-time updates for the inbox (new messages, unread counts)
  Stream<Either<Failure, List<Conversation>>> listenToConversations(
      String userId);

  /// Fetches a specific conversation by ID
  Future<Either<Failure, Conversation>> getConversationById(String id);

  /// Follows one conversation: a [ThreadSnapshot] of its newest page first,
  /// then each change to its messages and reactions.
  Stream<Either<Failure, ThreadUpdate>> listenToMessages(String conversationId);

  /// The page of messages just before [before], oldest first.
  Future<Either<Failure, MessagePage>> getOlderMessages({
    required String conversationId,
    required ChatMessage before,
  });

  /// These messages (database ids) as they are now, if in the conversation.
  Future<Either<Failure, List<ChatMessage>>> getMessagesByIds({
    required String conversationId,
    required List<String> messageIds,
  });

  /// Fetches available users to start a new chat with
  Future<Either<Failure, List<Participant>>> getAvailableUsers(
      String currentUserId);

  /// Creates a new conversation and sends the first message
  Future<Either<Failure, String>> createConversation({
    required List<String> participantIds,
    required String authorId,
    String? firstMessageText,
    List<File>? attachments,
    bool isGroup = false,
    String? groupName,
  });

  /// Send a message (Text, Image, or File)
  Future<Either<Failure, void>> sendMessage({
    required String conversationId,
    required String authorId,
    String? text,
    String? replyTo,
    List<File>? attachments,
  });

  /// Add or update a reaction
  Future<Either<Failure, void>> addReaction({
    required String conversationId,
    required String messageId,
    required String emoji,
    required String userId,
  });

  /// Marks a conversation as read by updating the user's last_read_at timestamp
  Future<Either<Failure, void>> markConversationAsRead({
    required String conversationId,
    required String userId,
  });
}
