import 'package:employeeos/view/chat/data/models/chat_message_model.dart';
import 'package:employeeos/view/chat/data/models/conversation_model.dart';
import 'package:employeeos/view/chat/domain/entities/chat_message.dart';
import 'package:employeeos/view/chat/domain/entities/conversation.dart';
import 'package:employeeos/view/chat/domain/entities/participant.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ChatMessageMapper.fromJson', () {
    test('splits attachments and caption, reactions go on caption', () {
      final msgs = ChatMessageMapper.fromJson({
        'id': 'm1',
        'sender_id': 'u1',
        'created_at': '2026-01-01T10:00:00Z',
        'body': 'look',
        'message_reactions': [
          {'id': 'r1', 'user_id': 'u2', 'emoji': '👍'}
        ],
        'attachments': [
          {
            'type': 'image/png',
            'preview': 'http://i',
            'name': 'a.png',
            'size': '12'
          },
          {'type': 'application/pdf', 'preview': 'http://f', 'name': 'b.pdf'},
        ],
      });
      expect(msgs.map((m) => m.runtimeType),
          [ImageMessage, FileMessage, TextMessage]);
      expect(msgs.map((m) => m.id), ['m1-att-0', 'm1-att-1', 'm1-text']);
      expect((msgs[0] as ImageMessage).size, 12);
      expect(msgs[0].reactions, isEmpty);
      expect(msgs[2].reactions.single.emoji, '👍');
      expect(msgs[2].reactions.single.id, 'r1');
    });

    test('attachment-only message puts reactions on first attachment', () {
      final msgs = ChatMessageMapper.fromJson({
        'id': 'm1',
        'reactions': [
          {'user_id': 'u2', 'emoji': '🔥'}
        ],
        'attachments': [
          {'type': 'image/jpeg'},
          {'type': 'image/jpeg'},
        ],
      });
      expect(msgs[0].reactions, hasLength(1));
      expect(msgs[1].reactions, isEmpty);
    });

    test('empty payload yields one blank text message with raw id', () {
      final msgs = ChatMessageMapper.fromJson({'id': 'm9'});
      expect(msgs.single, isA<TextMessage>());
      expect(msgs.single.id, 'm9');
    });

    test('dbId strips UI suffixes', () {
      final msgs = ChatMessageMapper.fromJson({
        'id': 'abc-123',
        'body': 'hi',
        'attachments': [
          {'type': 'image/png'}
        ],
      });
      expect(msgs.map((m) => m.dbId).toSet(), {'abc-123'});
    });
  });

  test('ConversationModel.fromJson parses group, participants and messages',
      () {
    final c = ConversationModel.fromJson({
      'conversation_id': 'c1',
      'is_group': true,
      'groups': {'group_name': 'Team'},
      'participants': [
        {
          'user_info': {'id': 'u1', 'full_name': 'A B', 'status': 'ONLINE'}
        },
        {'id': 'u2'},
      ],
      'messages': [
        {'id': 'm1', 'body': 'hey'}
      ],
    }, unreadCount: 3);
    expect(c.id, 'c1');
    expect(c.type, ConversationType.group);
    expect(c.name, 'Team');
    expect(c.unreadCount, 3);
    expect(c.participants[0].status, ParticipantStatus.online);
    expect(c.participants[1].name, 'Unknown');
    expect(c.participants[1].status, ParticipantStatus.offline);
    expect(c.messages.single, isA<TextMessage>());
  });
}
