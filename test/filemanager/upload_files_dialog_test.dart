import 'package:employeeos/view/filemanager/domain/index.dart' show PickedFile;
import 'package:employeeos/view/filemanager/presentation/widgets/dialogs/upload_files_dialog.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<List<List<PickedFile>>> pump(
    WidgetTester tester, {
    required List<PlatformFile> files,
    Set<String> existingNames = const {},
  }) async {
    final uploads = <List<PickedFile>>[];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: UploadFilesDialog(
          initialFiles: files,
          existingNames: existingNames,
          onUpload: (picked) async => uploads.add(picked),
        ),
      ),
    ));
    return uploads;
  }

  PlatformFile file(String name, int size) =>
      PlatformFile(name: name, size: size, path: '/tmp/$name');

  testWidgets('prefills initial files and uploads them', (tester) async {
    final uploads = await pump(tester, files: [file('a.txt', 10)]);

    expect(find.text('a.txt'), findsOneWidget);
    await tester.tap(find.text('Upload'));
    await tester.pump();

    expect(uploads.single.single.name, 'a.txt');
    expect(uploads.single.single.path, '/tmp/a.txt');
  });

  testWidgets('blocks files over 25 MB', (tester) async {
    final uploads = await pump(tester, files: [
      file('ok.txt', 10),
      file('big.mp4', UploadFilesDialog.maxFileBytes + 1),
    ]);

    expect(find.text('Too large. Max 25 MB per file'), findsOneWidget);
    await tester.tap(find.text('Upload'));
    await tester.pump();
    expect(uploads, isEmpty);
  });

  testWidgets('flags names already in the folder or repeated', (tester) async {
    final uploads = await pump(
      tester,
      files: [file('a.txt', 1), file('b.txt', 1), file('b.txt', 2)],
      existingNames: {'a.txt'},
    );

    expect(find.text('A file with this name is already here'), findsOneWidget);
    expect(find.text('Same name as another selected file'), findsNWidgets(2));
    await tester.tap(find.text('Upload'));
    await tester.pump();
    expect(uploads, isEmpty);
  });
}
