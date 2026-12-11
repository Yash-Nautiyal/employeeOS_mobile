import 'package:employeeos/view/chat/domain/index.dart';

class ReactionModel extends Reaction {
  ReactionModel({
    super.id,
    required super.userId,
    required super.emoji,
  });

  factory ReactionModel.fromJson(Map<String, dynamic> json) {
    return ReactionModel(
      id: json['id']?.toString(),
      userId: json['user_id']?.toString() ?? '',
      emoji: json['emoji']?.toString() ?? '',
    );
  }

  static Map<String, dynamic> toJSON(Reaction r) => {
        if (r.id != null) 'id': r.id,
        'user_id': r.userId,
        'emoji': r.emoji,
      };
}
