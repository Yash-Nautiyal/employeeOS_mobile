import 'package:flutter/material.dart';
import 'package:toastification/toastification.dart';

void showCustomToast({
  required BuildContext context,
  required ToastificationType type,
  required String title,
  String? description,
  // For callers above the Navigator, whose context has no Overlay.
  OverlayState? overlayState,
}) {
  toastification.show(
    context: context,
    overlayState: overlayState,
    type: type,
    style: ToastificationStyle.fillColored,
    title: Text(title),
    description: description != null ? Text(description) : null,
    alignment: Alignment.topCenter,
    autoCloseDuration: const Duration(seconds: 4),
    animationBuilder: (context, animation, alignment, child) {
      return ScaleTransition(scale: animation, child: child);
    },
    borderRadius: BorderRadius.circular(12.0),
    dragToClose: true,
    pauseOnHover: false,
    applyBlurEffect: true,
  );
}
