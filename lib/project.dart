import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

String newId() => DateTime.now().microsecondsSinceEpoch.toString();
Map<String,dynamic> clone(Map<String,dynamic> value) =>
    Map<String,dynamic>.from(jsonDecode(jsonEncode(value)) as Map);
double numAt(Map<String,dynamic> m,String key,[double fallback=0]) =>
    (m[key] as num?)?.toDouble() ?? fallback;

Map<String,dynamic> photoLayer(String path,{bool base=false,double x=.5,double y=.5,double w=1,double h=1}) => {
  'id':newId(),'type':'photo','path':path,'base':base,'x':x,'y':y,'w':w,'h':h,
  'zoom':1.0,'dx':0.0,'dy':0.0,'rotation':0.0,'cover':true,'flipX':false,'flipY':false,
  'locked':false,'opacity':1.0,'border':0.0,'borderColor':0xffffffff,
  'brightness':0.0,'contrast':0.0,'saturation':0.0,'warmth':0.0,'filter':'Original',
};
Map<String,dynamic> textLayer() => {
  'id':newId(),'type':'text','text':'Toca para editar','x':.5,'y':.5,'w':.88,'size':.075,
  'font':'sans-serif','color':0xffffffff,'opacity':1.0,'background':0x00000000,
  'strokeColor':0xff000000,'stroke':0.0,'shadowColor':0xff000000,'shadow':0.0,'blur':4.0,
  'padX':0.0,'padY':0.0,'radius':0.0,'letterSpacing':0.0,'lineHeight':1.0,
  'bold':true,'italic':false,'underline':false,'strike':false,'align':'center','rotation':0.0,'locked':false,
};
Map<String,dynamic> newProject({bool collage=false}) => {
  'id':newId(),'title':collage?'Collage sin título':'Proyecto sin título','ratio':.8,
  'background':0xff181818,'backgroundMode':'color','margin':0.0,'spacing':0.0,'corner':0.0,
  'collage':collage,'layers':<dynamic>[],'updated':DateTime.now().millisecondsSinceEpoch,'revision':0,
};

class ProjectStore {
  ProjectStore(this.root);
  final Directory root;
  final Set<String> fonts = {};
  static Future<ProjectStore> open() async {
    final d=await getApplicationDocumentsDirectory();
    final root=Directory('${d.path}/fotedit')..createSync(recursive:true);
    final s=ProjectStore(root);
    for(final e in ['projects','assets','fonts']) {
      Directory('${root.path}/$e').createSync(recursive:true);
    }
    await s.loadFonts();
    return s;
  }
  File _project(String id) => File('${root.path}/projects/$id.json');
  // Same-directory atomic replacement, with flush, so incomplete writes don't
  // replace the preceding complete revision.
  void save(Map<String,dynamic> p) {
    p['updated']=DateTime.now().millisecondsSinceEpoch;
    p['revision']=(p['revision'] as int? ?? 0)+1;
    final f=_project(p['id'] as String);
    final temp=File('${f.path}.tmp');
    temp.writeAsStringSync(jsonEncode(p),flush:true);
    temp.renameSync(f.path);
  }
  List<Map<String,dynamic>> list() {
    final out=<Map<String,dynamic>>[];
    for(final f in Directory('${root.path}/projects').listSync().whereType<File>()) {
      if(!f.path.endsWith('.json')) continue;
      try {out.add(Map<String,dynamic>.from(jsonDecode(f.readAsStringSync()) as Map));} catch (_) {}
    }
    out.sort((a,b)=>(b['updated'] as int).compareTo(a['updated'] as int));
    return out;
  }
  void delete(String id) {final f=_project(id); if(f.existsSync())f.deleteSync();}
  Map<String,dynamic> duplicate(Map<String,dynamic> p) {
    final c=clone(p); c['id']=newId(); c['title']='${p['title']} (copia)'; c['revision']=0;
    save(c);return c;
  }
  String absolute(String relative)=>'${root.path}/$relative';
  Future<String> importPhoto(String source) async {
    final name=source.split(Platform.pathSeparator).last;
    final ext=name.contains('.')?name.split('.').last.replaceAll(RegExp('[^a-zA-Z0-9]'),''):'jpg';
    final rel='assets/${newId()}.$ext';
    await File(source).copy(absolute(rel));return rel;
  }
  Future<String> importFont(String source) async {
    final name=source.split(Platform.pathSeparator).last;
    final family=name.replaceFirst(RegExp(r'\.[^.]+$'),'');
    final ext=name.split('.').last.toLowerCase();
    if(ext!='ttf'&&ext!='otf')throw FormatException('Fuente no compatible');
    final safe=family.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'),'_');
    final target=File('${root.path}/fonts/$safe.$ext');
    await File(source).copy(target.path);
    await _loadFont(target);return safe;
  }
  Future<void> _loadFont(File f) async {
    final family=f.uri.pathSegments.last.replaceFirst(RegExp(r'\.[^.]+$'),'');
    if(fonts.contains(family))return;
    final loader=FontLoader(family)..addFont(Future.value(ByteData.sublistView(await f.readAsBytes())));
    await loader.load();fonts.add(family);
  }
  Future<void> loadFonts() async {
    for(final f in Directory('${root.path}/fonts').listSync().whereType<File>()) {
      try{await _loadFont(f);}catch(_){}
    }
  }
}
