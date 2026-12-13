import 'package:equatable/equatable.dart';

enum UIActionType { success, error }

/// A one-shot message for the UI (toast). Each instance is distinct, so the
/// same text twice still triggers listeners twice.
class ChatUIAction extends Equatable {
  final UIActionType type;
  final String? message;
  final int _timestamp;

  ChatUIAction({required this.type, this.message})
      : _timestamp = DateTime.now().microsecondsSinceEpoch;

  ChatUIAction.error(String message)
      : this(type: UIActionType.error, message: message);

  @override
  List<Object?> get props => [type, message, _timestamp];
}
