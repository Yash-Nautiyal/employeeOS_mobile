import 'package:employeeos/view/recruitment/presentation/utils/quill/quill_description_codec.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {

  group('QuillDescriptionCodec', () {

    test('plain text', () {
      expect(QuillDescriptionCodec.decodeToDocument('hello').toPlainText(),
          'hello\n');
    });

    test('delta json', () {
      expect(
          QuillDescriptionCodec.decodeToDocument('[{"insert":"hi\\n"}]')
              .toPlainText(),
          'hi\n');
    });

    test('html round-trips text', () {
      final doc = QuillDescriptionCodec.decodeToDocument('<p>Hello <b>you</b></p>');
      expect(doc.toPlainText().trim(), 'Hello you');
      final html = QuillDescriptionCodec.encodeDocumentToHtml(doc);
      expect(html, contains('Hello'));
      expect(html, contains('<strong>you</strong>'));
    });
  });
}
