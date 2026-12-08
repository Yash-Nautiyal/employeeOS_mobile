import 'package:flutter/widgets.dart';
import 'package:toastification/toastification.dart';

import 'package:employeeos/core/index.dart';
import 'package:employeeos/view/chat/presentation/bloc/chat_ui_action.dart';

/// Shows a bloc's one-shot [action] as a toast.
void showChatAction(BuildContext context, ChatUIAction action) {
  final message = action.message;
  if (message == null) return;
  final isError = action.type == UIActionType.error;
  showCustomToast(
    context: context,
    title: isError ? 'Error' : 'Success',
    description: message,
    type: isError ? ToastificationType.error : ToastificationType.success,
  );
}
