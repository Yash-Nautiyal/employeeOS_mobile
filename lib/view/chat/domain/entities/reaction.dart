class Reaction {
  /// The row id; null when the source didn't send it.
  final String? id;
  final String userId;
  final String emoji;

  Reaction({
    this.id,
    required this.userId,
    required this.emoji,
  });
}
