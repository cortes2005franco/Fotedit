import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:file_selector/file_selector.dart' as fs;
import 'package:image_picker/image_picker.dart';
import 'package:gal/gal.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'project.dart';
import 'render.dart';
import 'grid.dart';

const accent = Color(0xFFFF3B6B);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store=await ProjectStore.open();
  runApp(Fotedit(store:store));
}
class Fotedit extends StatelessWidget {
  const Fotedit({super.key,required this.store});
  final ProjectStore store;
  @override Widget build(BuildContext context)=>MaterialApp(
    title:'Fotedit',debugShowCheckedModeBanner:false,
    theme:ThemeData(useMaterial3:true,brightness:Brightness.dark,colorScheme:ColorScheme.fromSeed(seedColor:accent,brightness:Brightness.dark).copyWith(primary:accent),scaffoldBackgroundColor:const Color(0xff111114),appBarTheme:const AppBarTheme(backgroundColor:Color(0xff111114),surfaceTintColor:Colors.transparent)),
    home:Home(store:store));
}
class Home extends StatefulWidget {
  const Home({super.key,required this.store});final ProjectStore store;
  @override State<Home> createState()=>_HomeState();
}
class _HomeState extends State<Home> {
  bool busy=false;
  Future<void> open(Map<String,dynamic> p) async {
    await Navigator.of(context).push(MaterialPageRoute(builder:(_)=>Editor(store:widget.store,initial:p)));
    if(mounted)setState((){});
  }
  Future<void> create({bool collage=false}) async {
    if(busy)return;setState(()=>busy=true);
    try{
      final picker=ImagePicker();
      final picks=collage?await picker.pickMultiImage(limit:20):[if(await picker.pickImage(source:ImageSource.gallery) case final XFile file)file];
      if(picks.isEmpty)return;
      final p=newProject(collage:collage);
      final paths=<String>[];
      for(final f in picks.take(20)){paths.add(await widget.store.importPhoto(f.path));}
      final cells=autoGrid(paths.length,numAt(p,'ratio',.8));
      p['autoLayout']=collage;
      for(var i=0;i<paths.length;i++){
        final r=cells[i];
        final l=photoLayer(paths[i],base:!collage,x:r.center.dx,y:r.center.dy,w:r.width,h:r.height);
        l['cell']=collage; (p['layers'] as List).add(l);
      }
      widget.store.save(p);
      if(mounted)await open(p);
    }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('No se pudo abrir: $e')));}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> rename(Map<String,dynamic> p)async{
    final c=TextEditingController(text:p['title'] as String);
    final result=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Nombre del proyecto'),content:TextField(controller:c,autofocus:true),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Cancelar')),FilledButton(onPressed:()=>Navigator.pop(ctx,c.text),child:const Text('Guardar'))]));
    c.dispose();if(result!=null&&result.trim().isNotEmpty){p['title']=result.trim();widget.store.save(p);setState((){});}
  }
  @override Widget build(BuildContext context){
    final projects=widget.store.list();
    return Scaffold(appBar:AppBar(title:const Text('Fotedit')),
      body:SafeArea(child:ListView(padding:const EdgeInsets.all(16),children:[
        Text('Crear nuevo proyecto',style:Theme.of(context).textTheme.titleLarge),
        const SizedBox(height:12),
        Row(children:[Expanded(child:_launch(Icons.photo_outlined,'Editar foto',()=>create())),const SizedBox(width:10),Expanded(child:_launch(Icons.grid_view_rounded,'Collage',()=>create(collage:true)))]),
        if(busy)const LinearProgressIndicator(),
        const SizedBox(height:24),Text('Mis proyectos',style:Theme.of(context).textTheme.titleLarge),
        if(projects.isEmpty)const Padding(padding:EdgeInsets.symmetric(vertical:32),child:Center(child:Text('Tus borradores aparecerán aquí.'))),
        for(final p in projects)Card(child:ListTile(
          leading:const Icon(Icons.layers_outlined),title:Text(p['title'] as String),subtitle:Text('Borrador · ${(p['layers'] as List).length} capas'),
          onTap:()=>open(p),trailing:PopupMenuButton<String>(onSelected:(v)async{
            if(v=='renombrar')await rename(p);
            if(v=='duplicar'){widget.store.duplicate(p);setState((){});}
            if(v=='borrar'){
              final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:const Text('¿Eliminar borrador?'),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Cancelar')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Eliminar'))]));
              if(ok==true){widget.store.delete(p['id'] as String);setState((){});}
            }
          },itemBuilder:(_)=>const [PopupMenuItem(value:'renombrar',child:Text('Renombrar')),PopupMenuItem(value:'duplicar',child:Text('Duplicar')),PopupMenuItem(value:'borrar',child:Text('Eliminar'))]))),
      ])));
  }
  Widget _launch(IconData icon,String text,VoidCallback onTap)=>Card(child:InkWell(onTap:busy?null:onTap,borderRadius:BorderRadius.circular(12),child:Padding(padding:const EdgeInsets.symmetric(vertical:25),child:Column(children:[Icon(icon,size:35,color:Theme.of(context).colorScheme.primary),const SizedBox(height:10),Text(text)]))));
}

class Editor extends StatefulWidget {
  const Editor({super.key,required this.store,required this.initial});
  final ProjectStore store;final Map<String,dynamic> initial;
  @override State<Editor> createState()=>_EditorState();
}
class _EditorState extends State<Editor>{
  late Map<String,dynamic> p;
  final images=<String,ui.Image>{};
  final undo=<Map<String,dynamic>>[],redo=<Map<String,dynamic>>[];
  String? selected;String panel='principal';
  bool loading=true,exporting=false,compare=false;
  Size previewSize=Size.zero;Offset? dragStart;double startZoom=1,startX=0,startY=0,startRotation=0;
  List get layers=>p['layers'] as List;
  Map<String,dynamic>? get layer{
    for(final l in layers){if(l['id']==selected)return l as Map<String,dynamic>;}return null;
  }
  @override void initState(){super.initState();p=clone(widget.initial);if(layers.isNotEmpty)selected=layers.first['id'] as String;_load();}
  Future<void> _load()async{
    try{
      final paths=<String>{for(final l in layers)if(l['type']=='photo')l['path'] as String,if(p['backgroundPath'] is String)p['backgroundPath'] as String};
      for(final path in paths){if(images.containsKey(path))continue;final im=await decodePhoto(widget.store.absolute(path),maxSide:1600);if(!mounted){im.dispose();return;}images[path]=im;}
    }catch(e){if(mounted)notice('No se pudo cargar una imagen: $e');}
    if(mounted)setState(()=>loading=false);
  }
  @override void dispose(){for(final im in images.values)im.dispose();super.dispose();}
  void notice(String msg)=>ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(msg)));
  void snapshot(){undo.add(clone(p));if(undo.length>60)undo.removeAt(0);redo.clear();}
  void persist(){try{widget.store.save(p);}catch(e){notice('No se pudo guardar el borrador: $e');}}
  void mutate(VoidCallback f,{bool history=true}){if(history)snapshot();setState(f);persist();}
  void change(String key,dynamic value,{bool history=true}){final l=layer;if(l==null)return;mutate(()=>l[key]=value,history:history);}
  void step(bool back){final from=back?undo:redo,to=back?redo:undo;if(from.isEmpty)return;to.add(clone(p));final rev=p['revision'];setState((){p=from.removeLast();p['revision']=rev;if(layer==null)selected=layers.isEmpty?null:layers.last['id'] as String;});persist();_load();}
  Future<String?> pickPhoto()async{
    final f=await ImagePicker().pickImage(source:ImageSource.gallery);if(f==null)return null;
    final rel=await widget.store.importPhoto(f.path);
    final im=await decodePhoto(widget.store.absolute(rel),maxSide:1600);
    if(!mounted){im.dispose();return null;}images[rel]=im;return rel;
  }
  Future<void> addPhoto({bool replace=false,bool background=false})async{
    try{
      final target=selected;final rel=await pickPhoto();if(rel==null||!mounted)return;
      if(background){mutate((){p['backgroundPath']=rel;p['backgroundMode']='image';});return;}
      if(replace){final matches=layers.where((l)=>l['id']==target).toList();if(matches.isEmpty)return;mutate(()=>matches.first['path']=rel);}
      else{final l=photoLayer(rel,w:.5,h:.5);mutate((){layers.add(l);selected=l['id'] as String;panel='foto';});}
    }catch(e){if(mounted)notice('Error al importar: $e');}
  }
  void addText(){final l=textLayer();mutate((){layers.add(l);selected=l['id'] as String;panel='texto';});editText();}
  Future<void> editText()async{
    final l=layer;if(l==null||l['type']!='text')return;
    final id=l['id'];final c=TextEditingController(text:l['text'] as String);snapshot();
    await showDialog<void>(context:context,barrierDismissible:false,builder:(ctx)=>AlertDialog(title:const Text('Editar texto'),content:TextField(controller:c,autofocus:true,maxLines:5,onChanged:(value){if(layer?['id']==id)change('text',value,history:false);}),actions:[FilledButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Hecho'))]));
    c.dispose();
  }
  Future<void> importFont()async{
    try{final picked=await fs.openFile(acceptedTypeGroups: const [fs.XTypeGroup(label:'Fuentes TTF y OTF', extensions:['ttf','otf'], uniformTypeIdentifiers:['public.font','public.truetype-font','public.opentype-font'])]);final path=picked?.path;if(path==null)return;final family=await widget.store.importFont(path);if(mounted)change('font',family);}catch(e){if(mounted)notice('Fuente no válida: $e');}
  }
  void duplicate(){final l=layer;if(l==null)return;final c=clone(l);c['id']=newId();c['base']=false;c['cell']=false;c['x']=(numAt(c,'x')+.025).clamp(0,1).toDouble();c['y']=(numAt(c,'y')+.025).clamp(0,1).toDouble();mutate((){layers.add(c);selected=c['id'] as String;});}
  void reorder(int delta){final l=layer;if(l==null||l['base']==true||l['cell']==true)return;final index=layers.indexOf(l);final min=layers.isNotEmpty&&layers.first['base']==true?1:0;final target=(index+delta).clamp(min,layers.length-1).toInt();if(index!=target)mutate((){layers.removeAt(index);layers.insert(target,l);});}
  void remove(){final l=layer;if(l==null||l['base']==true||l['cell']==true)return;mutate((){layers.remove(l);selected=layers.isEmpty?null:layers.last['id'] as String;panel='principal';});}
  void selectAt(Offset offset){
    for(final l in layers.reversed){if(layerRect(l as Map<String,dynamic>,previewSize).contains(offset)){setState((){selected=l['id'] as String;panel=l['type']=='text'?'texto':'foto';});return;}}
    setState((){selected=null;panel='principal';});
  }
  void scaleStart(ScaleStartDetails d){
    if(layer==null||!layerRect(layer!,previewSize).contains(d.localFocalPoint))selectAt(d.localFocalPoint);
    final l=layer;if(l==null||l['locked']==true)return;
    snapshot();dragStart=d.localFocalPoint;final base=l['base']==true||l['cell']==true;
    startX=numAt(l,base?'dx':'x');startY=numAt(l,base?'dy':'y');startZoom=numAt(l,l['type']=='text'?'size':'zoom',1);startRotation=numAt(l,'rotation');
  }
  void scaleUpdate(ScaleUpdateDetails d){
    final l=layer;if(l==null||dragStart==null||l['locked']==true)return;
    final delta=d.localFocalPoint-dragStart!;final base=l['base']==true||l['cell']==true;
    mutate((){
      final r=layerRect(l,previewSize);
      l['rotation']=startRotation+d.rotation*180/math.pi;
      l[base?'dx':'x']=(startX+delta.dx/(base?r.width:previewSize.width)).clamp(-1,2).toDouble();
      l[base?'dy':'y']=(startY+delta.dy/(base?r.height:previewSize.height)).clamp(-1,2).toDouble();
      l[l['type']=='text'?'size':'zoom']=(startZoom*d.scale).clamp(l['type']=='text' ? 0.01 : 0.1, l['type']=='text' ? 0.5 : 6.0).toDouble();
    },history:false);
  }
  void setRatio(double value){
    mutate((){
      p['ratio']=value;
      if(p['collage']==true&&p['autoLayout']==true){
        final cells=layers.where((l)=>l['cell']==true).toList();
        final rs=autoGrid(cells.length,value);
        for(var i=0;i<cells.length;i++){final r=rs[i];cells[i].addAll({'x':r.center.dx,'y':r.center.dy,'w':r.width,'h':r.height});}
      }
    });
  }
  void autoLayout(){
    final cells=layers.where((l)=>l['cell']==true).toList();
    final rs=autoGrid(cells.length,numAt(p,'ratio',.8));
    mutate((){p['autoLayout']=true;for(var i=0;i<cells.length;i++){final r=rs[i];cells[i].addAll({'x':r.center.dx,'y':r.center.dy,'w':r.width,'h':r.height});}});
  }
  void openPhotoPanel(String value){
    if(layer?['type']!='photo'){
      final photos=layers.where((l)=>l['type']=='photo').toList();
      if(photos.isEmpty)return;
      setState(()=>selected=photos.first['id'] as String);
    }
    setState(()=>panel=value);
  }
  void layoutCells(int columns){
    final cells=layers.where((l)=>l['cell']==true).toList();if(cells.isEmpty)return;
    mutate((){
      p['autoLayout']=false;final cols=math.min(columns,cells.length),rows=(cells.length/cols).ceil();
      for(var i=0;i<cells.length;i++){
        final count=math.min(cols,cells.length-(i~/cols)*cols);
        cells[i].addAll({'x':(i%cols+.5)/count,'y':(i~/cols+.5)/rows,'w':1/count,'h':1/rows});
      }
    });
  }
  Future<void> export()async{
    if(exporting)return;
    var width=2160;var format='PNG';final ratio=numAt(p,'ratio',.8);
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setLocal)=>AlertDialog(title:const Text('Exportar imagen'),content:Column(mainAxisSize:MainAxisSize.min,children:[
      DropdownButton<int>(value:width,isExpanded:true,items:[1080,1440,2160,3072,3840].map((v)=>DropdownMenuItem(value:v,child:Text('$v × ${(v/ratio).round()} px'))).toList(),onChanged:(v)=>setLocal(()=>width=v!)),
      DropdownButton<String>(value:format,isExpanded:true,items:['PNG','JPG'].map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:(v)=>setLocal(()=>format=v!)),
      const Text('La exportación usa las imágenes originales. JPG no conserva transparencia.')
    ]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancelar')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Guardar en galería'))])));
    if(ok!=true||!mounted)return;
    setState(()=>exporting=true);final full=<String,ui.Image>{};
    try{
      final height=(width/ratio).round();if(height*width>32000000)throw StateError('Reduce la resolución: máximo 32 megapíxeles por exportación.');
      final paths=<String>{for(final l in layers)if(l['type']=='photo')l['path'] as String,if(p['backgroundPath'] is String)p['backgroundPath'] as String};
      for(final path in paths){full[path]=await decodePhoto(widget.store.absolute(path));}
      final recorder=ui.PictureRecorder();final canvas=Canvas(recorder);final s=Size(width.toDouble(),height.toDouble());
      if(format=='JPG')canvas.drawRect(Offset.zero&s,Paint()..color=Colors.white);
      renderProject(canvas,s,p,full);
      final picture=recorder.endRecording();final result=await picture.toImage(width,height);picture.dispose();
      try{
        final data=await result.toByteData(format:format=='PNG'?ui.ImageByteFormat.png:ui.ImageByteFormat.rawRgba);
        if(data==null)throw StateError('No se pudo codificar la imagen');
        final bytes=format=='PNG'?data.buffer.asUint8List():img.encodeJpg(img.Image.fromBytes(width:width,height:height,bytes:data.buffer,order:img.ChannelOrder.rgba),quality:98);
        final dir=await getTemporaryDirectory();final file=File('${dir.path}/Fotedit_${newId()}.${format.toLowerCase()}');await file.writeAsBytes(bytes,flush:true);
        await Gal.putImage(file.path);persist();if(mounted)notice('Imagen guardada en galería.');
      }finally{result.dispose();}
    }catch(e){if(mounted)notice('No se pudo exportar: $e');}
    finally{for(final i in full.values)i.dispose();if(mounted)setState(()=>exporting=false);}
  }
  Widget tool(IconData icon,String label,VoidCallback action)=>Padding(padding:const EdgeInsets.symmetric(horizontal:2),child:InkWell(onTap:action,borderRadius:BorderRadius.circular(8),child:SizedBox(width:76,height:63,child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[Icon(icon,size:23),const SizedBox(height:5),Text(label,style:const TextStyle(fontSize:11),textAlign:TextAlign.center,maxLines:2)]))));
  Widget bar(List<Widget> children)=>SingleChildScrollView(scrollDirection:Axis.horizontal,child:Row(children:children));
  Widget slider(String title,double value,double min,double max,ValueChanged<double> change)=>Row(children:[SizedBox(width:90,child:Text(title,style:const TextStyle(fontSize:12))),Expanded(child:Slider(min:min,max:max,value:value.clamp(min,max).toDouble(),onChangeStart:(_)=>snapshot(),onChanged:change)),SizedBox(width:46,child:Text(value.toStringAsFixed(max<=6?2:0),style:const TextStyle(fontSize:12)))]);
  Widget ls(String title,String key,double min,double max,[double fallback=0])=>slider(title,numAt(layer!,key,fallback),min,max,(v)=>change(key,v,history:false));
  Widget ps(String title,String key,double min,double max,[double fallback=0])=>slider(title,numAt(p,key,fallback),min,max,(v)=>mutate(()=>p[key]=v,history:false));
  Widget colors(int current,ValueChanged<int> fn)=>SingleChildScrollView(scrollDirection:Axis.horizontal,child:Row(children:[
    for(final color in [0x00000000,0xffffffff,0xff000000,0xffe53935,0xffff9800,0xffffeb3b,0xff43a047,0xff00bcd4,0xff2196f3,0xff673ab7,0xffe91e63,0xff9e9e9e])Padding(padding:const EdgeInsets.all(4),child:InkWell(onTap:()=>fn(color),child:Container(width:35,height:35,decoration:BoxDecoration(color:Color(color),shape:BoxShape.circle,border:Border.all(color:current==color?Colors.lightBlueAccent:Colors.grey,width:current==color?3:1)),child:color==0?const Icon(Icons.block,size:19):null))),
    IconButton(tooltip:'Color hexadecimal',icon:const Icon(Icons.colorize),onPressed:()async{final c=TextEditingController(text:current.toRadixString(16).padLeft(8,'0'));final value=await showDialog<int>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Color ARGB hexadecimal'),content:TextField(controller:c,maxLength:8),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Cancelar')),FilledButton(onPressed:()=>Navigator.pop(ctx,int.tryParse(c.text,radix:16)),child:const Text('Aplicar'))]));c.dispose();if(value!=null)fn(value);})
  ]));
  Widget controls(){
    final l=layer;
    if(panel=='proporcion')return Column(children:[
      bar([for(final e in <String,double>{'1:1':1,'4:5':.8,'3:4':.75,'4:3':4/3,'9:16':9/16,'16:9':16/9,'2:3':2/3,'3:2':1.5,'5:4':1.25,'1:2':.5,'2:1':2,'3:1':3,'7:3':7/3,'8:3':8/3,'9:20':.45,'7:10':.7,'A4':210/297,'A5':148/210,'25×35':25/35,'35×45':35/45,'Carta':8.5/11,'Oficio':8.5/14,'Portada FB':820/312,'Header X':3}.entries)Padding(padding:const EdgeInsets.all(4),child:ChoiceChip(label:Text(e.key),selected:(numAt(p,'ratio')-e.value).abs()<.0001,onSelected:(_)=>setRatio(e.value)))]),
      slider('Personalizado',numAt(p,'ratio',.8),.3,3,setRatio)
    ]);
    if(panel=='fondo')return Column(children:[
      bar([tool(Icons.palette,'Color',()=>mutate(()=>p['backgroundMode']='color')),tool(Icons.gradient,'Degradado',()=>mutate((){p['backgroundMode']='gradient';p['background2']??=0xff000000;})),tool(Icons.blur_on,'Borroso',()=>mutate((){p['backgroundMode']='blur';if(l?['type']=='photo')p['backgroundPath']=l!['path'];})),tool(Icons.image,'Foto',()=>addPhoto(background:true)),tool(Icons.grid_on,'PNG',()=>mutate((){p['backgroundMode']='color';p['background']=0;}))]),
      colors(p['background'] as int,(c)=>mutate(()=>p['background']=c)),
      if(p['backgroundMode']=='gradient')colors(p['background2'] as int,(c)=>mutate(()=>p['background2']=c)),
      if(p['backgroundMode']=='blur')ps('Fuerza','blur',0,.08,.02)
    ]);
    if(panel=='collage')return Column(children:[
      bar([tool(Icons.auto_awesome_mosaic,'Automático',autoLayout),for(var c=1;c<=5;c++)tool(Icons.grid_on,'$c columnas',()=>layoutCells(c))]),
      ps('Exterior','margin',0,.12),ps('Interior','spacing',0,.08),ps('Redondeado','corner',0,.12),
      TextButton(onPressed:()=>mutate(()=>p.addAll({'margin':0.0,'spacing':0.0,'corner':0.0})),child:const Text('Restablecer'))
    ]);
    if(l==null)return const SizedBox(height:12);
    if(panel=='foto'&&l['type']=='photo')return Column(children:[
      bar([tool(l['locked']==true?Icons.lock:Icons.lock_open,'Bloquear',()=>change('locked',l['locked']!=true)),tool(Icons.swap_horiz,'Reemplazar',()=>addPhoto(replace:true)),tool(Icons.rotate_right,'90°',()=>change('rotation',numAt(l,'rotation')+90)),tool(Icons.fit_screen,'Ajustar',()=>change('cover',false)),tool(Icons.crop_free,'Rellenar',()=>change('cover',true)),tool(Icons.flip,'Horizontal',()=>change('flipX',l['flipX']!=true)),tool(Icons.flip_camera_android,'Vertical',()=>change('flipY',l['flipY']!=true)),tool(Icons.arrow_upward,'Adelantar',()=>reorder(1)),tool(Icons.arrow_downward,'Retroceder',()=>reorder(-1)),tool(Icons.copy,'Duplicar',duplicate),tool(Icons.delete_outline,'Eliminar',remove),tool(Icons.crop,'Recortar',()=>setState(()=>panel='recortar')),tool(Icons.filter,'Filtros',()=>setState(()=>panel='filtros')),tool(Icons.border_outer,'Contorno',()=>setState(()=>panel='fotoborde')),tool(Icons.tune,'Ajustes',()=>setState(()=>panel='ajustes'))]),
      ls('Zoom','zoom',.1,6,1),ls('Girar','rotation',-360,360),ls('Izq./der.','dx',-1,1),ls('Arriba/abajo','dy',-1,1)
    ]);
    if(panel=='recortar'&&l['type']=='photo')return Column(children:[
      const Text('Recorte no destructivo · porcentaje por lado',style:TextStyle(fontSize:12,color:Colors.white70)),
      ls('Izquierda','cropL',0,.45),ls('Derecha','cropR',0,.45),ls('Superior','cropT',0,.45),ls('Inferior','cropB',0,.45),
      bar([tool(Icons.rotate_left,'90° izquierda',()=>change('rotation',numAt(l,'rotation')-90)),tool(Icons.rotate_right,'90° derecha',()=>change('rotation',numAt(l,'rotation')+90)),tool(Icons.flip,'Horizontal',()=>change('flipX',l['flipX']!=true)),tool(Icons.flip_camera_android,'Vertical',()=>change('flipY',l['flipY']!=true))]),
      ls('Girar','rotation',-180,180),
      TextButton(onPressed:()=>mutate(()=>l.addAll({'cropL':0.0,'cropR':0.0,'cropT':0.0,'cropB':0.0,'rotation':0.0,'flipX':false,'flipY':false})),child:const Text('Restablecer'))
    ]);
    if(panel=='fotoborde'&&l['type']=='photo')return Column(children:[
      colors(l['borderColor'] as int? ?? 0xffffffff,(c)=>change('borderColor',c)),
      ls('Grosor','border',0,.05),ls('Opacidad','opacity',0,1,1)
    ]);
    if(panel=='filtros'&&l['type']=='photo')return Column(children:[
      bar([for(final name in filterPresets.keys)Padding(padding:const EdgeInsets.all(4),child:ChoiceChip(label:Text(name),selected:(l['filter']??'Original')==name,onSelected:(_)=>change('filter',name)))]),
      ls('Intensidad','filterStrength',0,1,1),
      TextButton(onPressed:()=>mutate(()=>l.addAll({'filter':'Original','filterStrength':1.0})),child:const Text('Restablecer'))
    ]);
    if(panel=='ajustes'&&l['type']=='photo')return Column(children:[
      ls('Brillo','brightness',-1,1),ls('Contraste','contrast',-1,1),ls('Saturación','saturation',-1,1),ls('Calor','warmth',-1,1),ls('Tinte','tint',-1,1),ls('Desvanecer','fade',0,1),ls('Viñeta','vignette',0,1),
      TextButton(onPressed:()=>mutate(()=>l.addAll({'brightness':0.0,'contrast':0.0,'saturation':0.0,'warmth':0.0,'tint':0.0,'fade':0.0,'vignette':0.0})),child:const Text('Restablecer'))
    ]);
    if(l['type']=='text'&&panel=='texto')return Column(children:[
      bar([tool(Icons.edit,'Teclado',editText),tool(Icons.copy,'Duplicar',duplicate),tool(Icons.content_copy,'Copiar texto',(){Clipboard.setData(ClipboardData(text:l['text'] as String));notice('Texto copiado');}),tool(Icons.font_download,'Fuente',()=>setState(()=>panel='fuente')),tool(Icons.palette,'Estilo',()=>setState(()=>panel='estilo')),tool(Icons.format_align_center,'Alinear',()=>setState(()=>panel='alinear')),tool(Icons.layers,'Fondo',()=>setState(()=>panel='textofondo')),tool(Icons.border_outer,'Borde',()=>setState(()=>panel='borde')),tool(Icons.blur_on,'Sombra',()=>setState(()=>panel='sombra')),tool(Icons.lock_outline,'Bloquear',()=>change('locked',l['locked']!=true)),tool(Icons.arrow_upward,'Adelantar',()=>reorder(1)),tool(Icons.arrow_downward,'Retroceder',()=>reorder(-1)),tool(Icons.delete_outline,'Eliminar',remove)]),
      ls('Tamaño','size',.01,.4,.075),ls('Giro','rotation',-180,180),ls('Ancho','w',.1,1.5,.88)
    ]);
    if(l['type']=='text'&&panel=='fuente')return Column(children:[TextButton.icon(onPressed:importFont,icon:const Icon(Icons.add),label:const Text('Importar TTF / OTF')),bar([for(final f in {'sans-serif','serif','monospace',...widget.store.fonts})Padding(padding:const EdgeInsets.all(4),child:ChoiceChip(label:Text(f,style:TextStyle(fontFamily:f)),selected:l['font']==f,onSelected:(_)=>change('font',f)))])]);
    if(l['type']=='text'&&panel=='estilo')return Column(children:[colors(l['color'] as int,(c)=>change('color',c)),ls('Tamaño','size',.01,.4,.075),ls('Opacidad','opacity',0,1,1)]);
    if(l['type']=='text'&&panel=='textofondo')return Column(children:[colors(l['background'] as int,(c)=>change('background',c)),slider('Opacidad',((l['background'] as int)>>24&255)/255,0,1,(v)=>change('background',((v*255).round()<<24)|((l['background'] as int)&0xffffff),history:false)),ls('Redondeado','radius',0,.1),ls('Horizontal','padX',0,.1),ls('Vertical','padY',0,.1)]);
    if(l['type']=='text'&&panel=='borde')return Column(children:[colors(l['strokeColor'] as int,(c)=>change('strokeColor',c)),ls('Grosor','stroke',0,.012)]);
    if(l['type']=='text'&&panel=='sombra')return Column(children:[colors(l['shadowColor'] as int,(c)=>change('shadowColor',c)),ls('Intensidad','shadow',0,1),ls('Difusión','blur',0,40,4)]);
    if(l['type']=='text'&&panel=='alinear')return Column(children:[
      bar([tool(Icons.format_bold,'Negrita',()=>change('bold',l['bold']!=true)),tool(Icons.format_italic,'Cursiva',()=>change('italic',l['italic']!=true)),tool(Icons.format_underline,'Subrayado',()=>change('underline',l['underline']!=true)),tool(Icons.strikethrough_s,'Tachado',()=>change('strike',l['strike']!=true)),tool(Icons.format_align_left,'Izquierda',()=>change('align','left')),tool(Icons.format_align_center,'Centro',()=>change('align','center')),tool(Icons.format_align_right,'Derecha',()=>change('align','right')),tool(Icons.text_fields,'MAYÚSCULAS',()=>change('text',(l['text'] as String).toUpperCase())),tool(Icons.text_format,'minúsculas',()=>change('text',(l['text'] as String).toLowerCase())),tool(Icons.title,'Inicial',()=>change('text',(l['text'] as String).replaceAllMapped(RegExp(r'\S+'),(m){final v=m[0]!.toLowerCase();return v[0].toUpperCase()+v.substring(1);})))]),
      ls('Letras','letterSpacing',-.15,.6),ls('Interlineado','lineHeight',.6,2.5,1)
    ]);
    return const SizedBox(height:12);
  }
  @override Widget build(BuildContext context){
    final l=layer;
    return Scaffold(appBar:AppBar(title:const Text('Fotedit'),actions:[
      IconButton(tooltip:'Deshacer',onPressed:undo.isEmpty?null:()=>step(true),icon:const Icon(Icons.undo)),IconButton(tooltip:'Rehacer',onPressed:redo.isEmpty?null:()=>step(false),icon:const Icon(Icons.redo)),
      TextButton(onPressed:exporting||loading?null:export,child:const Text('Guardar'))
    ]),body:SafeArea(child:Column(children:[
      if(exporting||loading)const LinearProgressIndicator(),
      Expanded(child:LayoutBuilder(builder:(ctx,box){
        final ratio=numAt(p,'ratio',.8);
        final w=math.min(box.maxWidth-24,(box.maxHeight-24)*ratio).clamp(1.0,double.infinity).toDouble();
        previewSize=Size(w,w/ratio);
        final original=compare?clone(p):p;
        if(compare){(original['layers'] as List).removeWhere((v)=>v['type']=='text'||(v['base']!=true&&v['cell']!=true));for(final v in original['layers'] as List){v.addAll({'brightness':0.0,'contrast':0.0,'saturation':0.0,'warmth':0.0,'tint':0.0,'fade':0.0,'vignette':0.0,'filter':'Original','cropL':0.0,'cropR':0.0,'cropT':0.0,'cropB':0.0,'zoom':1.0,'rotation':0.0,'dx':0.0,'dy':0.0,'flipX':false,'flipY':false});}}
        return Center(child:GestureDetector(onTapUp:(d)=>selectAt(d.localPosition),onScaleStart:scaleStart,onScaleUpdate:scaleUpdate,onScaleEnd:(_)=>dragStart=null,child:CustomPaint(size:previewSize,painter:EditorPainter(original,images,compare?null:selected))));
      })),
      Row(children:[const SizedBox(width:12),Expanded(child:Text(l==null?'Lienzo':l['type']=='text'?'Texto seleccionado':'Fotografía seleccionada',style:const TextStyle(fontSize:12,color:Colors.grey))),GestureDetector(onTapDown:(_)=>setState(()=>compare=true),onTapUp:(_)=>setState(()=>compare=false),onTapCancel:()=>setState(()=>compare=false),child:const Padding(padding:EdgeInsets.all(10),child:Icon(Icons.compare,size:20))) ]),
      const Divider(height:1),
      if(panel!='principal')ConstrainedBox(constraints:const BoxConstraints(maxHeight:250),child:SingleChildScrollView(child:Padding(padding:const EdgeInsets.symmetric(horizontal:8),child:Column(children:[Row(children:[IconButton(tooltip:'Volver',onPressed:()=>setState(()=>panel=l==null?'principal':l['type']=='text'?'texto':'foto'),icon:const Icon(Icons.arrow_back)),Expanded(child:Text(panel)),IconButton(tooltip:'Aplicar',onPressed:()=>setState(()=>panel='principal'),icon:const Icon(Icons.check))]),controls()])))),
      if(panel=='principal')bar([if(p['collage']==true)tool(Icons.grid_view,'Diseño',()=>setState(()=>panel='collage')),tool(Icons.aspect_ratio,'Encajar',()=>setState(()=>panel='proporcion')),tool(Icons.crop,'Recortar',()=>openPhotoPanel('recortar')),tool(Icons.filter,'Filtro',()=>openPhotoPanel('filtros')),tool(Icons.tune,'Ajustar',()=>openPhotoPanel('ajustes')),tool(Icons.text_fields,'Texto',addText),tool(Icons.add_photo_alternate,'Añadir',()=>addPhoto()),tool(Icons.palette,'Fondo',()=>setState(()=>panel='fondo')),if(l!=null)tool(Icons.layers,'Editar capa',()=>setState(()=>panel=l['type']=='text'?'texto':'foto'))]),
    ])));
  }
}
