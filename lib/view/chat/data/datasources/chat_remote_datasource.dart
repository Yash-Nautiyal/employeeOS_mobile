import 'dart:async';
import 'dart:io';

import 'package:mime/mime.dart';
import 'package:path/path.dart' as path;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:employeeos/view/chat/data/models/chat_message_model.dart';
import 'package:employeeos/view/chat/data/models/conversation_model.dart';
import 'package:employeeos/view/chat/domain/index.dart';

abstract class ChatRemoteDataSource {
  Future<List<ConversationModel>> getConversations(String userId);
  Stream<List<ConversationModel>> listenToConversations(String userId);
  Future<ConversationModel> getConversationById(String conversationId);

  /// The conversation with only its newest page of messages.
  Future<ThreadSnapshot> getConversationPage(String conversationId);

  /// The page of messages before the cursor (created_at, id), oldest first.
  Future<MessagePage> getMessagesPage(
    String conversationId, {
    required DateTime beforeCreatedAt,
    required String beforeId,
  });

  /// These messages, if they belong to the conversation; oldest first.
  Future<List<ChatMessage>> getMessagesByIds(
      String conversationId, List<String> messageIds);

  Stream<ThreadUpdate> listenToMessages(String conversationId);
  Future<List<Participant>> getAvailableUsers(String currentUserId);

  Future<String> createConversation({
    required List<String> participantIds,
    required String authorId,
    String? firstMessageText,
    List<File>? attachments,
    bool isGroup = false,
    String? groupName,
  });

  Future<void> sendMessage({
    required String conversationId,
    required String authorId,
    String? text,
    String? replyTo,
    List<File>? attachments,
  });

  Future<void> addReaction({
    required String conversationId,
    required String messageId,
    required String emoji,
    required String userId,
  });

  Future<void> markConversationAsRead(String conversationId, String userId);
}

class ChatRemoteDataSourceImpl implements ChatRemoteDataSource {
  final SupabaseClient supabase;

  ChatRemoteDataSourceImpl({required this.supabase});

  @override
  Future<List<ConversationModel>> getConversations(String userId) async {
    // The signed-in user's inbox (auth.uid() on the server); each
    // conversation carries only its newest message.
    final response = await supabase.rpc('get_inbox');

    final List<dynamic> data = response as List<dynamic>;

    return data
        .map((json) => ConversationModel.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  @override
  Stream<List<ConversationModel>> listenToConversations(String userId) {
    late StreamController<List<ConversationModel>> controller;
    RealtimeChannel? channel;
    Timer? reload;

    Future<void> fetchAndEmit() async {
      try {
        final conversations = await getConversations(userId);
        if (!controller.isClosed) {
          controller.add(conversations);
        }
      } catch (e) {
        if (!controller.isClosed) controller.addError(e);
      }
    }

    // One send fires a message event, then one per attachment row; reload
    // the inbox once for the whole burst.
    void scheduleReload() {
      reload?.cancel();
      reload = Timer(inboxDebounce, fetchAndEmit);
    }

    controller = StreamController<List<ConversationModel>>(
      onListen: () {
        fetchAndEmit();

        channel = supabase.channel('inbox_updates_$userId')
          ..onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'messages',
            callback: (payload) => scheduleReload(),
          )
          ..onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'attachments',
            callback: (payload) => scheduleReload(),
          )
          ..onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'chat_notifications',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'user_id',
              value: userId,
            ),
            callback: (payload) => scheduleReload(),
          )
          ..subscribe();
      },
      onCancel: () {
        reload?.cancel();
        channel?.unsubscribe();
        controller.close();
      },
    );

    return controller.stream;
  }

  @override
  Future<ConversationModel> getConversationById(String conversationId) async =>
      (await getConversationPage(conversationId)).conversation
          as ConversationModel;

  /// Messages per page; the RPCs cap it at 100.
  static const pageSize = 30;

  static const inboxDebounce = Duration(milliseconds: 300);

  /// Realtime events for one message (it, then each attachment row) within
  /// this window are fetched in one call.
  static const refreshBatch = Duration(milliseconds: 150);

  /// How long the thread waits for realtime to join before loading anyway.
  static const joinTimeout = Duration(seconds: 5);

  static List<ChatMessage> _messages(Object? rows) => [
        for (final m in (rows as List<dynamic>? ?? const []))
          ...ChatMessageMapper.fromJson(m as Map<String, dynamic>),
      ];

  @override
  Future<ThreadSnapshot> getConversationPage(String conversationId) async {
    final response = await supabase.rpc(
      'get_conversation_page',
      params: {'p_conversation_id': conversationId, 'p_limit': pageSize},
    );
    if (response == null) {
      throw Exception('Conversation not found');
    }
    final json = response as Map<String, dynamic>;
    return ThreadSnapshot(ConversationModel.fromJson(json),
        hasMore: json['has_more'] == true);
  }

  @override
  Future<MessagePage> getMessagesPage(
    String conversationId, {
    required DateTime beforeCreatedAt,
    required String beforeId,
  }) async {
    final response = await supabase.rpc('get_messages_page', params: {
      'p_conversation_id': conversationId,
      'p_limit': pageSize,
      'p_before_created_at': beforeCreatedAt.toUtc().toIso8601String(),
      'p_before_id': beforeId,
    }) as Map<String, dynamic>;
    return MessagePage(
      messages: _messages(response['messages']),
      hasMore: response['has_more'] == true,
    );
  }

  @override
  Future<List<ChatMessage>> getMessagesByIds(
      String conversationId, List<String> messageIds) async {
    final response = await supabase.rpc('get_messages_by_ids', params: {
      'p_conversation_id': conversationId,
      'p_message_ids': messageIds,
    });
    return _messages(response);
  }

  @override
  Stream<ThreadUpdate> listenToMessages(String conversationId) {
    late StreamController<ThreadUpdate> controller;
    RealtimeChannel? channel;
    Timer? joinWait;
    Timer? refreshWait;
    final refreshIds = <String>{};
    var loaded = false;

    Future<void> emit(Future<ThreadUpdate?> Function() load) async {
      try {
        final update = await load();
        if (update != null && !controller.isClosed) controller.add(update);
      } catch (e) {
        if (!controller.isClosed) controller.addError(e);
      }
    }

    void snapshot() {
      loaded = true;
      joinWait?.cancel();
      emit(() => getConversationPage(conversationId));
    }

    // Only the changed messages, not the whole thread.
    void refresh(Object? messageId) {
      if (messageId == null) return;
      refreshIds.add(messageId.toString());
      refreshWait ??= Timer(refreshBatch, () {
        refreshWait = null;
        final ids = refreshIds.toList();
        refreshIds.clear();
        emit(() async {
          final messages = await getMessagesByIds(conversationId, ids);
          // Empty: the messages are in another conversation.
          return messages.isEmpty ? null : MessagesChanged(messages);
        });
      });
    }

    controller = StreamController<ThreadUpdate>(
      onListen: () {
        // The load waits for realtime to join, so nothing sent in between is
        // missed; without realtime it still loads.
        joinWait = Timer(joinTimeout, () {
          if (!loaded) snapshot();
        });

        channel = supabase.channel('thread_$conversationId')
          ..onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'messages',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'conversation_id',
              value: conversationId,
            ),
            callback: (payload) {
              if (payload.eventType == PostgresChangeEvent.delete) {
                final id = payload.oldRecord['id'];
                if (id != null && !controller.isClosed) {
                  controller.add(MessageRemoved(id.toString()));
                }
              } else {
                refresh(payload.newRecord['id']);
              }
            },
          )
          // message_reactions has no conversation_id to filter on; the
          // thread ignores reactions on messages it hasn't loaded.
          ..onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'message_reactions',
            callback: (payload) {
              final row = payload.eventType == PostgresChangeEvent.delete
                  ? payload.oldRecord
                  : payload.newRecord;
              if (!controller.isClosed) {
                controller.add(ReactionChanged(
                  messageId: row['message_id']?.toString(),
                  reactionId: row['id']?.toString(),
                ));
              }
            },
          )
          // Unfiltered too; refresh drops other conversations' messages.
          ..onPostgresChanges(
            event: PostgresChangeEvent.insert,
            schema: 'public',
            table: 'attachments',
            callback: (payload) => refresh(payload.newRecord['message_id']),
          )
          ..subscribe((status, _) {
            switch (status) {
              // First join, or back after a drop: (re)load to catch up.
              case RealtimeSubscribeStatus.subscribed:
                snapshot();
              case RealtimeSubscribeStatus.channelError ||
                    RealtimeSubscribeStatus.timedOut:
                if (!loaded) snapshot();
              case RealtimeSubscribeStatus.closed:
                break;
            }
          });
      },
      onCancel: () {
        joinWait?.cancel();
        refreshWait?.cancel();
        channel?.unsubscribe();
        controller.close();
      },
    );

    return controller.stream;
  }

  @override
  Future<List<Participant>> getAvailableUsers(String currentUserId) async {
    // Only what the online strip and the picker show; no email or phone.
    final rows = await supabase
        .from('user_info')
        .select('id, full_name, avatar_url, status')
        .neq('id', currentUserId)
        .order('full_name');

    return rows.map((user) {
      ParticipantStatus status = ParticipantStatus.offline;
      switch ((user['status'] as String?)?.toLowerCase()) {
        case 'online':
          status = ParticipantStatus.online;
          break;
        case 'away':
          status = ParticipantStatus.away;
          break;
        case 'busy':
          status = ParticipantStatus.busy;
          break;
      }

      return Participant(
        id: user['id'] as String,
        name: user['full_name'] as String? ?? '',
        status: status,
        avatarUrl: user['avatar_url'] as String? ?? '',
      );
    }).toList();
  }

  @override
  Future<String> createConversation({
    required List<String> participantIds,
    required String authorId,
    String? firstMessageText,
    List<File>? attachments,
    bool isGroup = false,
    String? groupName,
  }) async {
    // Conversation, group row and participants in one transaction; the
    // signed-in user is added on the server. An existing one-to-one chat
    // comes back instead of a duplicate.
    final conversationId = (await supabase.rpc('create_conversation', params: {
      'p_participant_ids': participantIds,
      'p_is_group': isGroup,
      'p_group_name': groupName,
    }))
        .toString();

    await sendMessage(
      conversationId: conversationId,
      authorId: authorId,
      text: firstMessageText,
      attachments: attachments,
    );

    return conversationId;
  }

  @override
  Future<void> sendMessage({
    required String conversationId,
    required String authorId,
    String? text,
    String? replyTo,
    List<File>? attachments,
  }) async {
    final uploadedAttachments = <Map<String, dynamic>>[];

    if (attachments != null && attachments.isNotEmpty) {
      for (final (i, file) in attachments.indexed) {
        final fileName = path.basename(file.path);
        final fileExt = path.extension(file.path).replaceAll('.', '');
        final mimeType =
            lookupMimeType(file.path) ?? 'application/octet-stream';

        final storagePath =
            '$conversationId/${DateTime.now().millisecondsSinceEpoch}_$i.$fileExt';

        await supabase.storage.from('chat_attachment').upload(
              storagePath,
              file,
              fileOptions: FileOptions(contentType: mimeType),
            );

        final publicUrl =
            supabase.storage.from('chat_attachment').getPublicUrl(storagePath);

        uploadedAttachments.add({
          'name': fileName,
          'path': storagePath,
          'preview': publicUrl,
          'size': await file.length(),
          'type': mimeType,
          'created_at': DateTime.now().toUtc().toIso8601String(),
        });
      }
    }

    final messageData = {
      'conversation_id': conversationId,
      'sender_id': authorId,
      'body': text ?? '',
      'parent_id': replyTo,
      'content_type': uploadedAttachments.isNotEmpty ? 'media' : 'text',
      // created_at comes from the server clock.
    };

    final insertedMessage = await supabase
        .from('messages')
        .insert(messageData)
        .select('id')
        .single();

    final messageId = insertedMessage['id'];

    if (uploadedAttachments.isNotEmpty) {
      final attachmentsToInsert = uploadedAttachments.map((att) {
        att['message_id'] = messageId;
        return att;
      }).toList();

      await supabase.from('attachments').insert(attachmentsToInsert);
    }
  }

  @override
  Future<void> addReaction({
    required String conversationId,
    required String messageId,
    required String emoji,
    required String userId,
  }) async {
    // Reacts as the signed-in user (auth.uid() on the server).
    await supabase.rpc('toggle_chat_reaction', params: {
      'p_message_id': messageId,
      'p_emoji': emoji,
    });
  }

  @override
  Future<void> markConversationAsRead(
      String conversationId, String userId) async {
    await supabase
        .from('conversation_participants')
        .update({'last_read_at': DateTime.now().toUtc().toIso8601String()})
        .eq('conversation_id', conversationId)
        .eq('participant_id', userId);
  }
}
