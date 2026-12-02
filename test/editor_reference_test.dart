import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fotedit/main.dart';
import 'package:fotedit/project.dart';
import 'package:fotedit/render.dart';
void main(){
  testWidgets('Editor individual: barra principal, proporciones y menú de texto',(tester)async{
    final d=Directory.systemTemp.createTempSync('fotedit_gridart');
    try{
      Directory('${d.path}/projects').createSync();
      final store=ProjectStore(d);final p=newProject();
      (p['layers'] as List).add(textLayer()..['text']='5.0');store.save(p);
      await tester.pumpWidget(MaterialApp(home:Editor(store:store,initial:p)));
      await tester.pumpAndSettle();
      expect(find.text('GUARDAR'),findsOneWidget);
      expect(find.text('PROPORCIÓN'),findsOneWidget);
      await tester.tap(find.text('PROPORCIÓN'));await tester.pumpAndSettle();
      expect(find.text('IG 4:5'),findsOneWidget);
      await tester.tap(find.text('IG 1:1'));await tester.pumpAndSettle();
      expect(store.list().single['ratio'],1.0);
      await tester.tap(find.byTooltip('Aplicar'));await tester.pumpAndSettle();
      final paint=find.byWidgetPredicate((w)=>w is CustomPaint&&w.painter is EditorPainter);
      await tester.tapAt(tester.getCenter(paint));await tester.pumpAndSettle();
      expect(find.text('Teclado'),findsOneWidget);
      expect(find.text('Fuente'),findsOneWidget);
      expect(find.text('Curva'),findsOneWidget);
      expect(find.text('Oscuridad'),findsOneWidget);
      expect(tester.takeException(),isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    }finally{d.deleteSync(recursive:true);}
  });
}
