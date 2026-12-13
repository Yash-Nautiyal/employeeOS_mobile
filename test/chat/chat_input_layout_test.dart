import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:employeeos/core/theme/app_theme.dart';
import 'package:employeeos/view/chat/presentation/widgets/composer/chat_input.dart';

void main() {
  testWidgets('attach glyph is centred on the one-line field', (tester) async {
    final theme = AppTheme.lightTheme;
    await tester.pumpWidget(MaterialApp(
      theme: theme,
      home: Scaffold(
        body: Align(
          alignment: Alignment.bottomCenter,
          child: ChatInput(
            theme: theme,
            onSendText: (_) {},
            onPickImage: () {},
            onPickFile: () {},
            currentUserId: 'me',
            onCancelReply: () {},
            participants: const [],
          ),
        ),
      ),
    ));
    final glyph = tester.getRect(find.byType(SvgPicture).first);
    final field = tester.getRect(find.byType(TextField));
    expect(glyph.center.dy, moreOrLessEquals(field.center.dy, epsilon: 1));
    // Glyph and field end sit the same distance in from each side.
    final width = tester.getSize(find.byType(ChatInput)).width;
    expect(glyph.left, moreOrLessEquals(width - field.right, epsilon: 0.5));
  });
}
