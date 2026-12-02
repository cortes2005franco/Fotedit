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

const accent = Color(0xFF4778E5);
const panelColor=Color(0xFF1B1B1F);
const styleColor=Color(0xFF252525);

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
  String textStyle='estilo';bool showGrid=false;
  bool loading=true,exporting=false,compare=false;
  Size previewSize=Size.zero;Offset? dragStart;double startZoom=1,startX=0,startY=0,startRotation=0;
  List get layers=>p['layers'] as List;
  Map<String,dynamic>? get layer{
    for(final l in layers){if(l['id']==selected)return l as Map<String,dynamic>;}return null;
  }
  @override void initState(){super.initState();p=clone(widget.initial);_load();}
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
  void addText(){final l=textLayer();mutate((){layers.add(l);selected=l['id'] as String;panel='estilo';});editText();}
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
    for(final l in layers.reversed){if(layerRect(l as Map<String,dynamic>,previewSize).contains(offset)){setState((){selected=l['id'] as String;panel=l['type']=='text'?textStyle:'foto';});return;}}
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
  Widget tool(IconData icon,String label,VoidCallback action)=>Padding(padding:const EdgeInsets.symmetric(horizontal:2),child:InkWell(onTap:action,borderRadius:BorderRadius.circular(8),child:SizedBox(width:64,height:68,child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[Icon(icon,size:23),const SizedBox(height:4),Flexible(child:Text(label,style:const TextStyle(fontSize:11,height:1.15),textAlign:TextAlign.center,maxLines:2,overflow:TextOverflow.ellipsis))]))));
  Widget bar(List<Widget> children)=>SingleChildScrollView(scrollDirection:Axis.horizontal,child:Row(children:children));
  Widget slider(String title,double value,double min,double max,ValueChanged<double> change)=>Row(children:[SizedBox(width:90,child:Text(title,style:const TextStyle(fontSize:12))),Expanded(child:Slider(min:min,max:max,value:value.clamp(min,max).toDouble(),onChangeStart:(_)=>snapshot(),onChanged:change)),SizedBox(width:46,child:Text(value.toStringAsFixed(max<=6?2:0),style:const TextStyle(fontSize:12)))]);
  Widget ls(String title,String key,double min,double max,[double fallback=0])=>slider(title,numAt(layer!,key,fallback),min,max,(v)=>change(key,v,history:false));
  Widget ps(String title,String key,double min,double max,[double fallback=0])=>slider(title,numAt(p,key,fallback),min,max,(v)=>mutate(()=>p[key]=v,history:false));
  Widget colors(int current,ValueChanged<int> fn)=>SingleChildScrollView(scrollDirection:Axis.horizontal,child:Row(children:[
    for(final color in [0x00000000,0xffffffff,0xff000000,0xffe53935,0xffff0000,0xffff9800,0xffffff00,0xffffeb3b,0xff43a047,0xff00bcd4,0xff2196f3,0xff673ab7,0xffe91e63,0xff9e9e9e])Padding(padding:const EdgeInsets.all(4),child:InkWell(onTap:()=>fn(color),child:Container(width:43,height:43,decoration:BoxDecoration(color:Color(color),borderRadius:BorderRadius.circular(5),border:Border.all(color:current==color?accent:Colors.transparent,width:current==color?3:1)),child:color==0?const Icon(Icons.block,size:19):null))),
    IconButton(tooltip:'Color hexadecimal',icon:const Icon(Icons.colorize),onPressed:()async{final c=TextEditingController(text:current.toRadixString(16).padLeft(8,'0'));final value=await showDialog<int>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Color ARGB hexadecimal'),content:TextField(controller:c,maxLength:8),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Cancelar')),FilledButton(onPressed:()=>Navigator.pop(ctx,int.tryParse(c.text,radix:16)),child:const Text('Aplicar'))]));c.dispose();if(value!=null)fn(value);})
  ]));
  Widget controls(){
    final l=layer;
    if(panel=='proporcion')return ratioCards();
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
    if((panel=='foto'||panel=='posicion')&&l['type']=='photo')return photoStrip(l);
    if(panel=='zoom'&&l['type']=='photo')return Column(children:[ls('Zoom','zoom',.1,6,1),ls('Izquierda / derecha','dx',-1,1),ls('Arriba / abajo','dy',-1,1)]);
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
    if(l['type']=='text'&&panel=='curva')return Column(children:[ls('Curva','curve',-1,1),TextButton(onPressed:()=>change('curve',0.0),child:const Text('Restablecer'))]);
    if(l['type']=='text'&&panel=='preajuste')return bar([for(final e in <String,List<int>>{'Blanco':[0xffffffff,0,0xff000000],'Titular':[0xffffffff,0xffff0000,0xff000000],'Amarillo':[0xff000000,0xffffff00,0xff000000],'Contorno':[0xffffffff,0,0xffff0000]}.entries)Padding(padding:const EdgeInsets.all(5),child:ActionChip(label:Text(e.key,style:TextStyle(color:Color(e.value[0]),fontWeight:FontWeight.bold)),backgroundColor:Color(e.value[1]==0?0xff45454a:e.value[1]),onPressed:()=>mutate(()=>l.addAll({'color':e.value[0],'background':e.value[1],'strokeColor':e.value[2],'stroke':e.key=='Blanco'?0.0:.009,'bold':true}))))]);
    if(l['type']=='text'&&panel=='fuente')return Column(children:[TextButton.icon(onPressed:importFont,icon:const Icon(Icons.add),label:const Text('Importar TTF / OTF')),bar([for(final f in {'sans-serif','serif','monospace',...widget.store.fonts})Padding(padding:const EdgeInsets.all(4),child:ChoiceChip(label:Text(f,style:TextStyle(fontFamily:f)),selected:l['font']==f,onSelected:(_)=>change('font',f)))])]);
    if(l['type']=='text'&&panel=='estilo')return Column(children:[colors(l['color'] as int,(c)=>change('color',c)),ls('Tamaño','size',.01,.4,.075),ls('Opacidad','opacity',0,1,1)]);
    if(l['type']=='text'&&panel=='textofondo')return Column(children:[colors(l['background'] as int,(c)=>change('background',c)),slider('Opacidad',((l['background'] as int)>>24&255)/255,0,1,(v)=>change('background',((v*255).round()<<24)|((l['background'] as int)&0xffffff),history:false)),ls('Redondeado','radius',0,.15),ls('Vertical','padY',0,.3),ls('Horizontal','padX',0,.3)]);
    if(l['type']=='text'&&panel=='borde')return Column(children:[colors(l['strokeColor'] as int,(c)=>change('strokeColor',c)),ls('Grosor','stroke',0,.055)]);
    if(l['type']=='text'&&panel=='sombra')return Column(children:[colors(l['shadowColor'] as int,(c)=>change('shadowColor',c)),ls('Intensidad','shadow',0,1),ls('Difusión','blur',0,40,4)]);
    if(l['type']=='text'&&panel=='alinear')return Column(children:[
      bar([tool(Icons.format_bold,'Negrita',()=>change('bold',l['bold']!=true)),tool(Icons.format_italic,'Cursiva',()=>change('italic',l['italic']!=true)),tool(Icons.format_underline,'Subrayado',()=>change('underline',l['underline']!=true)),tool(Icons.strikethrough_s,'Tachado',()=>change('strike',l['strike']!=true)),tool(Icons.format_align_left,'Izquierda',()=>change('align','left')),tool(Icons.format_align_center,'Centro',()=>change('align','center')),tool(Icons.format_align_right,'Derecha',()=>change('align','right')),tool(Icons.text_fields,'MAYÚSCULAS',()=>change('text',(l['text'] as String).toUpperCase())),tool(Icons.text_format,'minúsculas',()=>change('text',(l['text'] as String).toLowerCase())),tool(Icons.title,'Inicial',()=>change('text',(l['text'] as String).replaceAllMapped(RegExp(r'\S+'),(m){final v=m[0]!.toLowerCase();return v[0].toUpperCase()+v.substring(1);})))]),
      ls('Letras','letterSpacing',-.15,.6),ls('Interlineado','lineHeight',.6,2.5,1)
    ]);
    return const SizedBox(height:12);
  }
  bool get editingText=>layer?['type']=='text'&&{'texto','estilo','textofondo','borde','sombra','alinear','fuente','preajuste','curva'}.contains(panel);
  bool get styling=>{'texto','estilo','textofondo','borde','sombra','alinear'}.contains(panel);
  void finishPanel(){setState((){panel='principal';selected=null;});persist();}
  void nudge(String key,double delta,double min,double max){final l=layer;if(l==null||l['locked']==true)return;change(key,(numAt(l,key,key=='zoom'?1:0)+delta).clamp(min,max).toDouble());}
  Widget photoStrip(Map<String,dynamic> l)=>Container(
    margin:const EdgeInsets.symmetric(horizontal:12,vertical:6),
    decoration:BoxDecoration(color:accent,borderRadius:BorderRadius.circular(5)),
    child:Row(children:[IconButton(tooltip:'Cerrar',onPressed:finishPanel,icon:const Icon(Icons.keyboard_arrow_down,color:Colors.white)),Expanded(child:bar(panel=='posicion'?[
      tool(Icons.zoom_in,'Acercar',()=>nudge('zoom',.05,.1,6)),
      tool(Icons.zoom_out,'Alejar',()=>nudge('zoom',-.05,.1,6)),
      tool(Icons.arrow_circle_left_outlined,'Izquierda',()=>nudge('dx',-.015,-1,1)),
      tool(Icons.arrow_circle_right_outlined,'Derecha',()=>nudge('dx',.015,-1,1)),
      tool(Icons.arrow_circle_up_outlined,'Arriba',()=>nudge('dy',-.015,-1,1)),
      tool(Icons.arrow_circle_down_outlined,'Abajo',()=>nudge('dy',.015,-1,1)),
      tool(Icons.tune,'Zoom',()=>setState(()=>panel='zoom')),
      tool(Icons.swap_horiz,'Imagen',()=>setState(()=>panel='foto')),
    ]:[
      tool(Icons.add_photo_alternate_outlined,'Reemplazar',()=>addPhoto(replace:true)),
      tool(Icons.rotate_right,'Girar',()=>change('rotation',numAt(l,'rotation')+90)),
      tool(Icons.fit_screen,'Ajustar',()=>mutate(()=>l.addAll({'cover':false,'zoom':1.0,'dx':0.0,'dy':0.0}))),
      tool(Icons.crop_free,'Rellenar',()=>mutate(()=>l.addAll({'cover':true,'zoom':1.0,'dx':0.0,'dy':0.0}))),
      tool(Icons.flip_camera_android,'Vertical',()=>change('flipY',l['flipY']!=true)),
      tool(Icons.flip,'Horizontal',()=>change('flipX',l['flipX']!=true)),
      tool(Icons.open_with,'Posición',()=>setState(()=>panel='posicion')),
      tool(Icons.crop,'Recortar',()=>setState(()=>panel='recortar')),
      tool(Icons.tune,'Ajustes',()=>setState(()=>panel='ajustes')),
      tool(Icons.border_outer,'Contorno',()=>setState(()=>panel='fotoborde')),
      tool(l['locked']==true?Icons.lock:Icons.lock_open,'Bloquear',()=>change('locked',l['locked']!=true)),
      if(l['base']!=true&&l['cell']!=true)...[tool(Icons.copy,'Duplicar',duplicate),tool(Icons.delete_outline,'Eliminar',remove)],
    ]))]));
  Widget ratioCards(){
    final bases=layers.where((v)=>v['base']==true);
    final im=bases.isEmpty?null:images[bases.first['path']];
    final original=im==null?numAt(p,'ratio',.8):im.width/im.height;
    final ratios=<String,double>{'Original':original,'IG 1:1':1,'IG 4:5':.8,'25×35mm':25/35,'35×45mm':35/45,'3:4':.75,'5:4':1.25,'4:3':4/3,'2:3':2/3,'3:2':1.5,'9:16':9/16,'16:9':16/9,'1:2':.5,'2:1':2,'3:1':3,'7:3':7/3,'8:3':8/3,'9:20':.45,'7:10':.7,'A4':210/297,'A5':148/210,'Carta':8.5/11,'Oficio':8.5/14,'Portada FB':820/312,'Header X':3};
    return Column(children:[bar([ratioTile('Personalizado',1,false,()async{
      final c=TextEditingController(text:numAt(p,'ratio',.8).toStringAsFixed(3));
      final result=await showDialog<double>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Proporción personalizada'),content:TextField(controller:c,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'Ancho / alto')),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Cancelar')),FilledButton(onPressed:()=>Navigator.pop(ctx,double.tryParse(c.text.replaceAll(',','.'))),child:const Text('Aplicar'))]));
      c.dispose();if(result!=null&&result>=.3&&result<=3&&mounted)setRatio(result);
    },icon:Icons.tune),for(final e in ratios.entries)ratioTile(e.key,e.value,(numAt(p,'ratio')-e.value).abs()<.0001,()=>setRatio(e.value))])]);
  }
  Widget ratioTile(String name,double ratio,bool active,VoidCallback onTap,{IconData? icon})=>InkWell(onTap:onTap,child:SizedBox(width:81,height:94,child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[
    SizedBox(height:64,child:Center(child:Container(width:ratio>=1?48:48*ratio,height:ratio>=1?48/ratio:48,decoration:BoxDecoration(color:active?accent:const Color(0xFF49494F),borderRadius:BorderRadius.circular(4)),child:Icon(icon??Icons.aspect_ratio,size:22,color:active?Colors.white:Colors.white54)))),
    Text(name,style:TextStyle(fontSize:11,color:active?accent:Colors.white60),maxLines:1)
  ])));
  Widget textTab(IconData icon,String name,bool active,VoidCallback onTap)=>Expanded(child:InkWell(onTap:onTap,child:Container(height:52,decoration:BoxDecoration(color:active?styleColor:panelColor,borderRadius:BorderRadius.circular(8)),child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[Icon(icon,color:active?accent:Colors.white,size:23),const SizedBox(height:3),Text(name,style:TextStyle(fontSize:10,color:active?accent:Colors.white))]))));
  Widget textPanel()=>Column(mainAxisSize:MainAxisSize.min,children:[
    Container(color:panelColor,child:Row(children:[
      textTab(Icons.keyboard,'Teclado',false,editText),
      textTab(Icons.text_fields,'Fuente',panel=='fuente',()=>setState(()=>panel='fuente')),
      textTab(Icons.palette,'Estilo',styling,()=>setState(()=>panel=textStyle)),
      textTab(Icons.star_outline,'Preajuste',panel=='preajuste',()=>setState(()=>panel='preajuste')),
      textTab(Icons.architecture,'Curva',panel=='curva',()=>setState(()=>panel='curva')),
      IconButton(tooltip:'Aplicar texto',onPressed:finishPanel,icon:const Icon(Icons.check,size:28))
    ])),
    Container(color:styleColor,padding:const EdgeInsets.fromLTRB(8,6,8,10),child:Column(children:[
      if(styling)bar([for(final e in {'estilo':'Texto','textofondo':'Fondo','borde':'Borde','sombra':'Oscuridad','alinear':'Alinear'}.entries)Padding(padding:const EdgeInsets.symmetric(horizontal:4),child:ChoiceChip(label:Text(e.value),showCheckmark:false,selectedColor:accent,backgroundColor:const Color(0xFF49494F),shape:const StadiumBorder(),side:BorderSide.none,selected:panel==e.key,onSelected:(_)=>setState(()=>panel=textStyle=e.key)))]),
      controls()
    ]))
  ]);
  void layerMenu()async{
    final l=layer;if(l==null)return;
    final action=await showModalBottomSheet<String>(context:context,builder:(ctx)=>SafeArea(child:Wrap(children:[
      for(final e in <String,IconData>{'Duplicar':Icons.copy,'Copiar texto':Icons.content_copy,'Adelantar':Icons.arrow_upward,'Retroceder':Icons.arrow_downward,'Bloquear / desbloquear':Icons.lock_outline,'Eliminar':Icons.delete_outline}.entries)
      if(e.key!='Copiar texto'||l['type']=='text')ListTile(leading:Icon(e.value),title:Text(e.key),onTap:()=>Navigator.pop(ctx,e.key))
    ])));
    if(!mounted)return;
    switch(action){case 'Duplicar':duplicate();break;case 'Copiar texto':Clipboard.setData(ClipboardData(text:l['text'] as String));break;case 'Adelantar':reorder(1);break;case 'Retroceder':reorder(-1);break;case 'Bloquear / desbloquear':change('locked',l['locked']!=true);break;case 'Eliminar':remove();break;default:break;}
  }
  @override Widget build(BuildContext context){
    final l=layer;
    final compact=panel=='principal'||panel=='foto'||panel=='posicion';
    return Scaffold(appBar:compact?AppBar(title:const SizedBox.shrink(),actions:[
      IconButton(tooltip:'Deshacer',onPressed:undo.isEmpty?null:()=>step(true),icon:const Icon(Icons.undo)),IconButton(tooltip:'Rehacer',onPressed:redo.isEmpty?null:()=>step(false),icon:const Icon(Icons.redo)),
      TextButton(onPressed:exporting||loading?null:export,child:const Text('GUARDAR',style:TextStyle(fontWeight:FontWeight.bold,fontSize:16,color:accent))),
      PopupMenuButton<String>(onSelected:(v){if(v=='grid')setState(()=>showGrid=!showGrid);if(v=='layers')showModalBottomSheet<void>(context:context,builder:(ctx)=>SafeArea(child:ListView(shrinkWrap:true,children:[for(final item in layers.reversed)ListTile(leading:Icon(item['type']=='text'?Icons.text_fields:Icons.image),title:Text(item['type']=='text'?item['text'] as String:item['base']==true?'Imagen principal':'Fotografía'),onTap:(){Navigator.pop(ctx);setState((){selected=item['id'] as String;panel=item['type']=='text'?textStyle:'foto';});})])));},itemBuilder:(_)=>[PopupMenuItem(value:'grid',child:Text(showGrid?'Ocultar cuadrícula':'Mostrar cuadrícula')),const PopupMenuItem(value:'layers',child:Text('Capas'))])
    ]):null,body:SafeArea(child:Column(children:[
      if(exporting||loading)const LinearProgressIndicator(),
      Expanded(child:LayoutBuilder(builder:(ctx,box){
        final ratio=numAt(p,'ratio',.8);
        final inset=editingText?24.0:0.0;
        final w=math.min(box.maxWidth-inset,(box.maxHeight-12)*ratio).clamp(1.0,double.infinity).toDouble();
        previewSize=Size(w,w/ratio);
        final original=compare?clone(p):p;
        if(compare){(original['layers'] as List).removeWhere((v)=>v['type']=='text'||(v['base']!=true&&v['cell']!=true));for(final v in original['layers'] as List){v.addAll({'brightness':0.0,'contrast':0.0,'saturation':0.0,'warmth':0.0,'tint':0.0,'fade':0.0,'vignette':0.0,'filter':'Original','cropL':0.0,'cropR':0.0,'cropT':0.0,'cropB':0.0,'zoom':1.0,'rotation':0.0,'dx':0.0,'dy':0.0,'flipX':false,'flipY':false});}}
        final rect=l==null?null:layerRect(l,previewSize);
        final handles=editingText&&rect!=null;
        return Center(child:SizedBox(width:previewSize.width,height:previewSize.height,child:Stack(clipBehavior:Clip.none,children:[
          Positioned.fill(child:GestureDetector(onTapUp:(d)=>selectAt(d.localPosition),onScaleStart:scaleStart,onScaleUpdate:scaleUpdate,onScaleEnd:(_){setState(()=>dragStart=null);},child:RepaintBoundary(child:CustomPaint(size:previewSize,painter:EditorPainter(original,images,compare?null:selected,grid:showGrid||dragStart!=null))))),
          if(handles)Positioned(top:(rect!.top-29).clamp(0.0,math.max(0.0,previewSize.height-30)).toDouble(),left:(rect!.center.dx-64).clamp(0.0,math.max(0.0,previewSize.width-128)).toDouble(),child:Row(mainAxisSize:MainAxisSize.min,children:[
            for(final e in <IconData,VoidCallback>{Icons.close:remove,Icons.edit:editText,Icons.open_in_full:()=>setState(()=>panel='texto'),Icons.more_horiz:layerMenu}.entries)Padding(padding:const EdgeInsets.symmetric(horizontal:2),child:InkWell(onTap:e.value,child:CircleAvatar(radius:14,backgroundColor:e.key==Icons.close?Colors.black:accent,child:Icon(e.key,color:Colors.white,size:17))))
          ])),
          if(handles)Positioned(left:(rect!.right-9).clamp(0.0,math.max(0.0,previewSize.width-18)).toDouble(),top:(rect!.center.dy-9).clamp(0.0,math.max(0.0,previewSize.height-18)).toDouble(),child:GestureDetector(onHorizontalDragStart:(_)=>snapshot(),onHorizontalDragUpdate:(d)=>change('w',(numAt(layer!,'w',.88)+d.delta.dx*2/previewSize.width).clamp(.1,1.5).toDouble(),history:false),child:const CircleAvatar(radius:9,backgroundColor:accent)))
        ])));
      })),
      if(editingText)ConstrainedBox(constraints:BoxConstraints(maxHeight:MediaQuery.sizeOf(context).height*.43),child:SingleChildScrollView(child:textPanel()))
      else if(panel=='foto'||panel=='posicion')controls()
      else if(panel!='principal')Container(color:panelColor,child:Column(mainAxisSize:MainAxisSize.min,children:[
        Row(children:[IconButton(tooltip:'Volver',onPressed:()=>setState(()=>panel='principal'),icon:const Icon(Icons.close)),Expanded(child:Text(switch(panel){'proporcion'=>'Proporción','fondo'=>'Fondo','filtros'=>'Filtro','ajustes'=>'Ajustar','zoom'=>'Posición','recortar'=>'Recortar',_=>'Editar'},textAlign:TextAlign.center,style:const TextStyle(fontWeight:FontWeight.w600))),IconButton(tooltip:'Aplicar',onPressed:finishPanel,icon:const Icon(Icons.check,size:28))]),
        ConstrainedBox(constraints:BoxConstraints(maxHeight:MediaQuery.sizeOf(context).height*.30),child:SingleChildScrollView(child:Padding(padding:const EdgeInsets.symmetric(horizontal:8),child:controls())))
      ]))
      else ...[
        Container(decoration:BoxDecoration(color:const Color(0xff39393d),borderRadius:BorderRadius.circular(30)),child:Row(mainAxisSize:MainAxisSize.min,children:[
          TextButton(onPressed:()=>setState(()=>panel='proporcion'),child:const Text('PROPORCIÓN',style:TextStyle(color:Colors.white))),
          Container(width:1,height:23,color:Colors.white24),
          TextButton(onPressed:()=>setState(()=>panel='fondo'),child:const Text('FONDO',style:TextStyle(color:Colors.white))),
        ])),
        const SizedBox(height:8),
        Container(color:panelColor,child:bar([
          tool(Icons.text_fields,'Texto',addText),tool(Icons.filter,'Filtro',()=>openPhotoPanel('filtros')),tool(Icons.add_photo_alternate_outlined,'Añadir',()=>addPhoto()),tool(Icons.crop,'Recortar',()=>openPhotoPanel('recortar')),tool(Icons.tune,'Ajustar',()=>openPhotoPanel('ajustes')),tool(Icons.open_with,'Posición',()=>openPhotoPanel('posicion')),tool(Icons.image_outlined,'Imagen',()=>openPhotoPanel('foto')),if(p['collage']==true)tool(Icons.grid_view,'Diseño',()=>setState(()=>panel='collage'))
        ])),
      ],
    ])));
  }
}
