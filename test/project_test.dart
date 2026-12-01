import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:fotedit/project.dart';
void main(){
  test('Autoguardado recupera contenido y revisiones; duplicar no modifica original',(){
    final d=Directory.systemTemp.createTempSync('fotedit_test');
    try{
      Directory('${d.path}/projects').createSync();
      final store=ProjectStore(d);
      final p=newProject();final l=textLayer();l['text']='Último cambio';(p['layers'] as List).add(l);
      store.save(p);l['text']='Última edición';store.save(p);
      final saved=store.list().single;
      expect(saved['revision'],2);expect((saved['layers'] as List).single['text'],'Última edición');
      final duplicate=store.duplicate(saved);expect(duplicate['id'],isNot(saved['id']));
      expect(store.list().length,2);
    }finally{d.deleteSync(recursive:true);}
  });
}
