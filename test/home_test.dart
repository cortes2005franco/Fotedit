import 'package:flutter_test/flutter_test.dart';
import 'package:fotedit/main.dart';
import 'package:fotedit/project.dart';
import 'dart:io';

void main() {
  testWidgets('Pantalla inicial de Fotedit se construye', (tester) async {
    final dir = Directory.systemTemp.createTempSync('fotedit_home');
    try {
      Directory('${dir.path}/projects').createSync();
      final store = ProjectStore(dir);
      await tester.pumpWidget(Fotedit(store: store));
      expect(find.text('Fotedit'), findsOneWidget);
      expect(find.text('Editar foto'), findsOneWidget);
      expect(find.text('Collage'), findsOneWidget);
      expect(tester.takeException(), isNull);
    } finally {
      dir.deleteSync(recursive: true);
    }
  });
}
