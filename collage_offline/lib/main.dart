import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:gal/gal.dart';
import 'package:image_picker/image_picker.dart';
import 'grid.dart';

const accent = Color(0xFFFF3B6B);
const ratios = <String,double>{'1:1':1,'4:5':4/5,'3:4':3/4,'9:16':9/16,'16:9':16/9};
void main()=>runApp(const App());

class App extends StatelessWidget {
  const App({super.key});
  @override
  Widget build(BuildContext context)=>MaterialApp(
    title:'Fotedit Collage',debugShowCheckedModeBanner:false,
    theme:ThemeData(useMaterial3:true,brightness:Brightness.dark,
      scaffoldBackgroundColor:const Color(0xFF111114),
      colorScheme:ColorScheme.fromSeed(seedColor:accent,brightness:Brightness.dark).copyWith(primary:accent),
      appBarTheme:const AppBarTheme(backgroundColor:Color(0xFF111114),surfaceTintColor:Colors.transparent),
      sliderTheme:const SliderThemeData(activeTrackColor:accent,thumbColor:accent)),
    home:const HomeScreen());
}
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override State<HomeScreen> createState()=>_HomeScreenState();
}
class _HomeScreenState extends State<HomeScreen>{
  bool picking=false;
  List<XFile> photos=[];
  @override void initState(){super.initState();recover();}
  Future<void> recover() async {
    if(!Platform.isAndroid)return;
    try{
      final response=await ImagePicker().retrieveLostData();
      final files=response.files;
      if(mounted&&!picking&&photos.isEmpty&&files!=null&&files.isNotEmpty){
        setState(()=>photos=files.take(20).toList());
      }
    }catch(_){}
  }
  Future<void> pick() async {
    if(picking)return;
    setState(()=>picking=true);
    try{
      final files=await ImagePicker().pickMultiImage(limit:20);
      if(mounted&&files.isNotEmpty)setState(()=>photos=files.take(20).toList());
    }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('No se pudieron abrir las fotos: $e')));}
    finally{if(mounted)setState(()=>picking=false);}
  }
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('Fotedit',style:TextStyle(fontWeight:FontWeight.bold)),actions:[Padding(padding:const EdgeInsets.only(right:16),child:Text('${photos.length}/20'))]),
    body:SafeArea(child:Column(children:[
      Expanded(child:photos.isEmpty?Center(child:Column(mainAxisSize:MainAxisSize.min,children:[
        const Icon(Icons.grid_view_rounded,size:72,color:accent),const SizedBox(height:16),
        const Text('Elige hasta 20 fotos',style:TextStyle(fontSize:20,fontWeight:FontWeight.w600)),
        const SizedBox(height:8),const Text('Rejilla automática',style:TextStyle(color:Colors.white54)),
        const SizedBox(height:24),FilledButton.icon(onPressed:picking?null:pick,icon:const Icon(Icons.photo_library_outlined),label:const Text('Elegir fotos'))
      ])):GridView.builder(padding:const EdgeInsets.all(12),gridDelegate:const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:4,crossAxisSpacing:6,mainAxisSpacing:6),itemCount:photos.length,itemBuilder:(context,i)=>Stack(fit:StackFit.expand,children:[
        ClipRRect(borderRadius:BorderRadius.circular(5),child:Image.file(File(photos[i].path),cacheWidth:360,fit:BoxFit.cover,errorBuilder:(_,__,___)=>const Icon(Icons.broken_image))),
        Positioned(right:3,top:3,child:CircleAvatar(radius:12,backgroundColor:accent,child:Text('${i+1}',style:const TextStyle(color:Colors.white,fontSize:12))))
      ]))),
      if(picking)const LinearProgressIndicator(),
      if(photos.isNotEmpty)Padding(padding:const EdgeInsets.all(12),child:Row(children:[
        OutlinedButton(onPressed:picking?null:pick,child:const Text('Elegir fotos')),
        const SizedBox(width:12),Expanded(child:FilledButton(onPressed:picking?null:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>EditorScreen(photos:List.of(photos)))),child:const Text('Próximo')))
      ]))
    ])));
}

class CellPose {
  final double x,y,zoom,angle;
  const CellPose({this.x=0,this.y=0,this.zoom=1,this.angle=0});
}
class EditorSnapshot {
  final String ratio;
  final double border;
  final Color background;
  final List<CellPose> poses;
  EditorSnapshot(this.ratio,this.border,this.background,List<CellPose> values):poses=List.of(values);
}
Rect cellBounds(Rect r,Size s,double border){
  final rect=Rect.fromLTWH(r.left*s.width,r.top*s.height,r.width*s.width,r.height*s.height);
  final gap=border*s.width/360;
  final inset=math.min(gap/2,math.min(rect.width,rect.height)*.45);
  return rect.deflate(inset);
}
Future<ui.Image> decode(XFile file,int maxSide)async{
  final buffer=await ui.ImmutableBuffer.fromUint8List(await file.readAsBytes());
  ui.ImageDescriptor? descriptor;
  ui.Codec? codec;
  try{
    descriptor=await ui.ImageDescriptor.encoded(buffer);
    final longest=math.max(descriptor.width,descriptor.height);
    final scale=math.min(1.0,maxSide/longest);
    codec=await descriptor.instantiateCodec(targetWidth:math.max(1,(descriptor.width*scale).round()),targetHeight:math.max(1,(descriptor.height*scale).round()));
    return (await codec.getNextFrame()).image;
  }finally{codec?.dispose();descriptor?.dispose();buffer.dispose();}
}
void drawCell(Canvas c,Rect r,ui.Image image,CellPose p){
  final iw=image.width.toDouble(),ih=image.height.toDouble();
  final cover=math.max(r.width/iw,r.height/ih);
  c.save();c.clipRect(r);
  c.translate(r.center.dx+p.x*r.width,r.center.dy+p.y*r.height);
  c.rotate(p.angle);c.scale(p.zoom);
  c.drawImageRect(image,Rect.fromLTWH(0,0,iw,ih),Rect.fromCenter(center:Offset.zero,width:iw*cover,height:ih*cover),Paint()..filterQuality=FilterQuality.high);
  c.restore();
}
class EditorScreen extends StatefulWidget {
  final List<XFile> photos;
  const EditorScreen({super.key,required this.photos});
  @override State<EditorScreen> createState()=>_EditorScreenState();
}
class _EditorScreenState extends State<EditorScreen>{
  String ratio='1:1',panel='Diseño';
  double border=4;
  Color bg=Colors.white;
  late List<CellPose> poses;
  final undo=<EditorSnapshot>[];
  final previews=<ui.Image?>[];
  bool loading=true,busy=false,gestureChanged=false;
  int? active;
  CellPose? start;
  Offset focal=Offset.zero;
  Size canvasSize=Size.zero;
  List<Rect> get rects=>autoGrid(widget.photos.length,ratios[ratio]!);
  @override void initState(){super.initState();poses=List.generate(widget.photos.length,(_)=>const CellPose());previews.addAll(List.filled(widget.photos.length,null));load();}
  Future<void> load()async{
    for(var i=0;i<widget.photos.length;i++){
      try{final im=await decode(widget.photos[i],900);if(!mounted){im.dispose();return;}setState(()=>previews[i]=im);}
      catch(_){if(!mounted)return;}
    }
    if(mounted)setState(()=>loading=false);
  }
  @override void dispose(){for(final p in previews){p?.dispose();}super.dispose();}
  void snapshot(){undo.add(EditorSnapshot(ratio,border,bg,poses));if(undo.length>60)undo.removeAt(0);}
  void undoLast(){if(undo.isEmpty||busy)return;final s=undo.removeLast();setState((){ratio=s.ratio;border=s.border;bg=s.background;poses=s.poses;});}
  void startGesture(ScaleStartDetails d){
    if(busy||loading)return;
    for(var i=0;i<rects.length;i++){
      if(cellBounds(rects[i],canvasSize,border).contains(d.localFocalPoint)){active=i;start=poses[i];focal=d.localFocalPoint;gestureChanged=false;return;}
    }
    active=null;start=null;
  }
  void move(ScaleUpdateDetails d){
    final i=active;final s=start;if(i==null||s==null||busy)return;
    final r=cellBounds(rects[i],canvasSize,border);if(r.isEmpty)return;
    final k=(s.zoom*d.scale).clamp(.25,8.0).toDouble()/s.zoom;
    final old=r.center+Offset(s.x*r.width,s.y*r.height);
    final v=old-focal,a=d.rotation;
    final rotated=Offset(v.dx*math.cos(a)-v.dy*math.sin(a),v.dx*math.sin(a)+v.dy*math.cos(a))*k;
    final center=d.localFocalPoint+rotated;
    if(!gestureChanged){snapshot();gestureChanged=true;}
    setState(()=>poses[i]=CellPose(x:(center.dx-r.center.dx)/r.width,y:(center.dy-r.center.dy)/r.height,zoom:s.zoom*k,angle:s.angle+a));
  }
  void notice(String s)=>ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(s)));
  Future<void> save()async{
    if(busy||loading)return;
    if(previews.any((x)=>x==null)){notice('No se pudieron leer todas las fotografías.');return;}
    setState(()=>busy=true);
    final aspect=ratios[ratio]!;
    final w=aspect>=1?3840:(3840*aspect).round(),h=aspect>=1?(3840/aspect).round():3840;
    final size=Size(w.toDouble(),h.toDouble());
    final current=rects;
    final recorder=ui.PictureRecorder();final canvas=Canvas(recorder);
    final decoded=<ui.Image>[];
    ui.Picture? picture;ui.Image? output;
    try{
      canvas.drawColor(bg,BlendMode.src);
      for(var i=0;i<widget.photos.length;i++){
        final r=cellBounds(current[i],size,border);
        final target=(math.max(r.width,r.height)*math.max(1.0,poses[i].zoom)*1.5).ceil().clamp(1,4096).toInt();
        final im=await decode(widget.photos[i],target);decoded.add(im);drawCell(canvas,r,im,poses[i]);
      }
      picture=recorder.endRecording();output=await picture.toImage(w,h);
      final bytes=await output.toByteData(format:ui.ImageByteFormat.png);
      if(bytes==null)throw StateError('No se pudo codificar PNG.');
      await Gal.putImageBytes(bytes.buffer.asUint8List(bytes.offsetInBytes,bytes.lengthInBytes),album:'Fotedit');
      if(mounted)notice('Guardado en galería · $w × $h');
    }catch(e){if(mounted)notice('No se pudo guardar: $e');}
    finally{
      if(recorder.isRecording)recorder.endRecording().dispose();
      output?.dispose();picture?.dispose();for(final im in decoded){im.dispose();}
      if(mounted)setState(()=>busy=false);
    }
  }
  Widget ratioOptions()=>SizedBox(height:88,child:ListView(scrollDirection:Axis.horizontal,padding:const EdgeInsets.symmetric(horizontal:12),children:[
    for(final e in ratios.entries)Padding(padding:const EdgeInsets.symmetric(horizontal:5),child:InkWell(onTap:busy?null:(){if(ratio!=e.key){snapshot();setState(()=>ratio=e.key);}},child:SizedBox(width:64,child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[
      SizedBox(width:43,height:44,child:Center(child:AspectRatio(aspectRatio:e.value,child:DecoratedBox(decoration:BoxDecoration(border:Border.all(color:ratio==e.key?accent:Colors.white54,width:2),borderRadius:BorderRadius.circular(3)))))),
      const SizedBox(height:5),Text(e.key,style:TextStyle(color:ratio==e.key?accent:Colors.white70))
    ]))))
  ]));
  Widget borderOptions()=>Row(children:[const SizedBox(width:16),const Icon(Icons.border_outer,size:20),Expanded(child:Slider(value:border,min:0,max:24,onChangeStart:busy?null:(_)=>snapshot(),onChanged:busy?null:(v)=>setState(()=>border=v))),SizedBox(width:42,child:Text(border.round().toString()))]);
  Widget colorOptions()=>SizedBox(height:72,child:ListView(scrollDirection:Axis.horizontal,padding:const EdgeInsets.symmetric(horizontal:12),children:[
    for(final c in [Colors.white,Colors.black,const Color(0xFFF2E8DC),const Color(0xFFE53935),const Color(0xFF3949AB),const Color(0xFF43A047),const Color(0xFFFDD835),accent])
      Padding(padding:const EdgeInsets.all(7),child:InkWell(onTap:busy?null:(){if(c!=bg){snapshot();setState(()=>bg=c);}},child:Center(child:Container(width:42,height:42,decoration:BoxDecoration(color:c,shape:BoxShape.circle,border:Border.all(color:c==bg?accent:Colors.white30,width:c==bg?3:1)),child:c==bg?Icon(Icons.check,color:c.computeLuminance()>.5?Colors.black:Colors.white):null))))
  ]));
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('Collage'),actions:[
      IconButton(tooltip:'Deshacer',onPressed:undo.isEmpty||busy?null:undoLast,icon:const Icon(Icons.undo)),
      TextButton(onPressed:busy||loading?null:save,child:const Text('GUARDAR',style:TextStyle(fontWeight:FontWeight.bold)))
    ]),
    body:SafeArea(child:Column(children:[
      if(loading||busy)const LinearProgressIndicator(),
      Expanded(child:LayoutBuilder(builder:(context,c){
        final aspect=ratios[ratio]!;
        final width=math.min(c.maxWidth,c.maxHeight*aspect);
        canvasSize=Size(width,width/aspect);
        return Center(child:GestureDetector(behavior:HitTestBehavior.opaque,onScaleStart:startGesture,onScaleUpdate:move,onScaleEnd:(_){active=null;start=null;},child:CustomPaint(size:canvasSize,painter:CollagePainter(rects,poses,previews,border,bg))));
      })),
      Container(color:const Color(0xFF1A1A1D),child:Column(mainAxisSize:MainAxisSize.min,children:[
        Row(children:[for(final entry in {'Diseño':Icons.grid_view_rounded,'Borde':Icons.border_outer,'Fondo':Icons.palette_outlined}.entries)Expanded(child:InkWell(onTap:()=>setState(()=>panel=entry.key),child:Padding(padding:const EdgeInsets.symmetric(vertical:13),child:Column(children:[Icon(entry.value,color:panel==entry.key?accent:Colors.white70),const SizedBox(height:4),Text(entry.key,style:TextStyle(color:panel==entry.key?accent:Colors.white70))]))))]),
        const Divider(height:1),
        if(panel=='Diseño')ratioOptions(),
        if(panel=='Borde')borderOptions(),
        if(panel=='Fondo')colorOptions()
      ]))
    ])));
}
class CollagePainter extends CustomPainter{
  final List<Rect> rects;final List<CellPose> poses;final List<ui.Image?> images;
  final double border;final Color background;
  CollagePainter(this.rects,this.poses,this.images,this.border,this.background);
  @override void paint(Canvas canvas,Size size){
    canvas.save();canvas.clipRect(Offset.zero&size);canvas.drawColor(background,BlendMode.src);
    for(var i=0;i<rects.length;i++){
      final r=cellBounds(rects[i],size,border);final im=images[i];
      if(im!=null){drawCell(canvas,r,im,poses[i]);}else{canvas.drawRect(r,Paint()..color=Colors.grey.shade800);}
    }
    canvas.restore();
  }
  @override bool shouldRepaint(covariant CollagePainter oldDelegate)=>true;
}
