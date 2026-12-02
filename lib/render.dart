import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'project.dart';

Future<ui.Image> decodePhoto(String path,{int? maxSide}) async {
  final bytes=await File(path).readAsBytes();
  final codec=await ui.instantiateImageCodec(bytes,targetWidth:maxSide,allowUpscaling:false);
  try{return (await codec.getNextFrame()).image;}finally{codec.dispose();}
}

Rect layerRect(Map<String,dynamic> l,Size s) {
  final w=numAt(l,'w',1)*s.width;
  final h=l['type']=='text'?numAt(l,'size',.075)*s.width*3:numAt(l,'h',1)*s.height;
  return Rect.fromCenter(center:Offset(numAt(l,'x',.5)*s.width,numAt(l,'y',.5)*s.height),width:w,height:h);
}
Color colorAt(Map<String,dynamic> l,String key,[int fallback=0xffffffff])=>Color(l[key] as int? ?? fallback);
// Original local filter recipes, independent of commercial asset packs.
const filterPresets=<String,List<double>>{
  'Original':[0,0,0,0],
  'Limpio':[.08,.08,.05,0],
  'Cálido':[.03,.03,.12,.28],
  'Frío':[.02,.12,-.08,-.28],
  'Vintage':[.08,-.18,-.35,.32],
  'B&N':[0,.14,-1,0],
  'Intenso':[0,.20,.35,.02],
  'Suave':[.10,-.22,-.12,.04],
};
ColorFilter adjustments(Map<String,dynamic> l) {
  final preset=filterPresets[l['filter']]??filterPresets['Original']!;
  final mix=numAt(l,'filterStrength',1).clamp(0,1).toDouble();
  final fade=numAt(l,'fade').clamp(0,1).toDouble();
  final sat=(1+numAt(l,'saturation')+preset[2]*mix).clamp(0,2).toDouble();
  final c=(1+numAt(l,'contrast')+preset[1]*mix).clamp(.1,2).toDouble()*(1-fade*.38);
  final b=(numAt(l,'brightness')+preset[0]*mix)*100+(1-c)*128+fade*12;
  final t=(numAt(l,'warmth')+preset[3]*mix)*45;
  final tint=numAt(l,'tint')*30;
  final r=.213*(1-sat),g=.715*(1-sat),bl=.072*(1-sat);
  return ColorFilter.matrix([(r+sat)*c,g*c,bl*c,0,b+t+tint/2,r*c,(g+sat)*c,bl*c,0,b-tint,r*c,g*c,(bl+sat)*c,0,b-t+tint/2,0,0,0,1,0]);
}
void renderProject(Canvas canvas,Size s,Map<String,dynamic> p,Map<String,ui.Image> images) {
  final bounds=Offset.zero&s;
  canvas.save();canvas.clipRect(bounds);
  final bg=colorAt(p,'background',0xff181818);
  if(p['backgroundMode']=='gradient'){
    canvas.drawRect(bounds,Paint()..shader=ui.Gradient.linear(Offset.zero,Offset(s.width,s.height),[bg,colorAt(p,'background2',0xff000000)]));
  }else if(p['backgroundMode']=='blur'&&images.isNotEmpty){
    final im=images[p['backgroundPath']]??images.values.first;
    final fit=applyBoxFit(BoxFit.cover,Size(im.width.toDouble(),im.height.toDouble()),s);
    canvas.saveLayer(bounds,Paint()..imageFilter=ui.ImageFilter.blur(sigmaX:numAt(p,'blur',.02)*s.width,sigmaY:numAt(p,'blur',.02)*s.width));
    canvas.drawImageRect(im,Alignment.center.inscribe(fit.source,Offset.zero&Size(im.width.toDouble(),im.height.toDouble())),bounds,Paint()..filterQuality=FilterQuality.high);
    canvas.restore();
  }else if(p['backgroundMode']=='image'&&images[p['backgroundPath']]!=null){
    final im=images[p['backgroundPath']]!;
    final fit=applyBoxFit(BoxFit.cover,Size(im.width.toDouble(),im.height.toDouble()),s);
    canvas.drawImageRect(im,Alignment.center.inscribe(fit.source,Offset.zero&Size(im.width.toDouble(),im.height.toDouble())),bounds,Paint()..filterQuality=FilterQuality.high);
  }else{canvas.drawRect(bounds,Paint()..color=bg);}
  for(final raw in p['layers'] as List){
    final l=Map<String,dynamic>.from(raw as Map);
    var rect=layerRect(l,s);
    if(l['type']=='photo'){
      final im=images[l['path']];if(im==null)continue;
      if(l['cell']==true){
        final margin=numAt(p,'margin')*s.width;
        final gap=numAt(p,'spacing')*s.width/2;
        rect=Rect.fromLTRB(rect.left+(rect.left<1?margin:gap),rect.top+(rect.top<1?margin:gap),rect.right-(rect.right>s.width-1?margin:gap),rect.bottom-(rect.bottom>s.height-1?margin:gap));
      }
      if(rect.width<=0||rect.height<=0)continue;
      canvas.save();
      final radius=l['cell']==true?numAt(p,'corner')*s.width:0.0;
      final rr=RRect.fromRectAndRadius(rect,Radius.circular(radius));
      canvas.clipRRect(rr);
      canvas.translate(rect.center.dx+numAt(l,'dx')*rect.width,rect.center.dy+numAt(l,'dy')*rect.height);
      canvas.rotate(numAt(l,'rotation')*math.pi/180);
      canvas.scale((l['flipX']==true?-1.0:1.0)*numAt(l,'zoom',1),(l['flipY']==true?-1.0:1.0)*numAt(l,'zoom',1));
      final iw=im.width.toDouble(),ih=im.height.toDouble();
      final src=Rect.fromLTRB(iw*numAt(l,'cropL').clamp(0,.45),ih*numAt(l,'cropT').clamp(0,.45),iw*(1-numAt(l,'cropR').clamp(0,.45)),ih*(1-numAt(l,'cropB').clamp(0,.45)));
      final fit=l['cover']==false?math.min(rect.width/src.width,rect.height/src.height):math.max(rect.width/src.width,rect.height/src.height);
      final dest=Rect.fromCenter(center:Offset.zero,width:src.width*fit,height:src.height*fit);
      canvas.drawImageRect(im,src,dest,Paint()..filterQuality=FilterQuality.high..colorFilter=adjustments(l)..color=Colors.white.withValues(alpha:numAt(l,'opacity',1).clamp(0,1).toDouble()));
      canvas.restore();
      final vignette=numAt(l,'vignette').clamp(0,1).toDouble();
      if(vignette>0){canvas.save();canvas.clipRRect(rr);canvas.drawRect(rect,Paint()..shader=ui.Gradient.radial(rect.center,math.max(rect.width,rect.height)*.68,[Colors.transparent,Colors.black.withValues(alpha:vignette*.8)],[.3,1]));canvas.restore();}
      if(numAt(l,'border')>0)canvas.drawRRect(rr,Paint()..style=PaintingStyle.stroke..strokeWidth=numAt(l,'border')*s.width..color=colorAt(l,'borderColor'));
    }else if(l['type']=='text'){
      final content=l['text'] as String? ?? '';
      final size=numAt(l,'size',.075)*s.width;
      final align=switch(l['align']){'left'=>TextAlign.left,'right'=>TextAlign.right,_=>TextAlign.center};
      final decorations=<TextDecoration>[if(l['underline']==true)TextDecoration.underline,if(l['strike']==true)TextDecoration.lineThrough];
      final style=TextStyle(fontFamily:l['font'] as String?,fontSize:size,fontWeight:l['bold']==true?FontWeight.bold:FontWeight.normal,fontStyle:l['italic']==true?FontStyle.italic:FontStyle.normal,letterSpacing:numAt(l,'letterSpacing')*size,height:numAt(l,'lineHeight',1),decoration:TextDecoration.combine(decorations),color:colorAt(l,'color').withValues(alpha:numAt(l,'opacity',1).clamp(0,1).toDouble()),shadows:[if(numAt(l,'shadow')>0)Shadow(color:colorAt(l,'shadowColor').withValues(alpha:numAt(l,'shadow').clamp(0,1).toDouble()),offset:Offset(size*.04,size*.04),blurRadius:numAt(l,'blur',4)*s.width/1080)]);
      final curve=numAt(l,'curve');
      if(curve.abs()>.001&&content.isNotEmpty&&!content.contains('\n')){drawCurvedText(canvas,rect,s,l,style,content,curve);continue;}
      final tp=TextPainter(text:TextSpan(text:content,style:style),textDirection:TextDirection.ltr,textAlign:align)..layout(maxWidth:rect.width);
      canvas.save();canvas.translate(rect.center.dx,rect.center.dy);canvas.rotate(numAt(l,'rotation')*math.pi/180);
      final offset=Offset(-tp.width/2,-tp.height/2);
      final px=numAt(l,'padX')*s.width,py=numAt(l,'padY')*s.width;
      final bgRect=Rect.fromLTWH(offset.dx-px,offset.dy-py,tp.width+2*px,tp.height+2*py);
      canvas.drawRRect(RRect.fromRectAndRadius(bgRect,Radius.circular(numAt(l,'radius')*s.width)),Paint()..color=colorAt(l,'background',0));
      if(numAt(l,'stroke')>0){
        final outline=TextPainter(text:TextSpan(text:content,style:style.copyWith(shadows:[],foreground:Paint()..style=PaintingStyle.stroke..strokeWidth=numAt(l,'stroke')*s.width..color=colorAt(l,'strokeColor'))),textDirection:TextDirection.ltr,textAlign:align)..layout(maxWidth:rect.width);
        outline.paint(canvas,offset);outline.dispose();
      }
      tp.paint(canvas,offset);tp.dispose();canvas.restore();
    }
  }
  canvas.restore();
}
// Single-line text on an arc; multiline text remains straight.
void drawCurvedText(Canvas canvas,Rect rect,Size s,Map<String,dynamic> l,TextStyle style,String content,double curve){
  final glyphs=content.runes.map(String.fromCharCode).toList();
  final painters=glyphs.map((g)=>TextPainter(text:TextSpan(text:g,style:style),textDirection:TextDirection.ltr)..layout()).toList();
  final total=painters.fold<double>(0,(sum,p)=>sum+p.width);
  if(total<=0){for(final p in painters){p.dispose();}return;}
  final radius=total/(curve.abs()*math.pi*1.5);
  double distance=-total/2;
  canvas.save();canvas.translate(rect.center.dx,rect.center.dy);canvas.rotate(numAt(l,'rotation')*math.pi/180);
  for(var i=0;i<painters.length;i++){
    final p=painters[i],g=glyphs[i];final angle=(distance+p.width/2)/radius;
    canvas.save();canvas.translate(radius*math.sin(angle),curve.sign*radius*(1-math.cos(angle)));canvas.rotate(curve.sign*angle);
    final off=Offset(-p.width/2,-p.height/2);
    final bg=Rect.fromLTWH(off.dx-numAt(l,'padX')*s.width,off.dy-numAt(l,'padY')*s.width,p.width+2*numAt(l,'padX')*s.width,p.height+2*numAt(l,'padY')*s.width);
    canvas.drawRRect(RRect.fromRectAndRadius(bg,Radius.circular(numAt(l,'radius')*s.width)),Paint()..color=colorAt(l,'background',0));
    if(numAt(l,'stroke')>0){final outline=TextPainter(text:TextSpan(text:g,style:style.copyWith(shadows:[],foreground:Paint()..style=PaintingStyle.stroke..strokeWidth=numAt(l,'stroke')*s.width..color=colorAt(l,'strokeColor'))),textDirection:TextDirection.ltr)..layout();outline.paint(canvas,off);outline.dispose();}
    p.paint(canvas,off);canvas.restore();distance+=p.width;p.dispose();
  }
  canvas.restore();
}
class EditorPainter extends CustomPainter {
  EditorPainter(this.project,this.images,this.selected,{this.grid=false});
  final bool grid;
  final Map<String,dynamic> project;
  final Map<String,ui.Image> images;
  final String? selected;
  @override void paint(Canvas canvas,Size size){
    final tile=size.width/24;
    for(double y=0;y<size.height;y+=tile){for(double x=0;x<size.width;x+=tile){canvas.drawRect(Rect.fromLTWH(x,y,tile,tile),Paint()..color=((x/tile).round()+(y/tile).round())%2==0?Colors.grey.shade700:Colors.grey.shade500);}}
    renderProject(canvas,size,project,images);
    if(grid){final paint=Paint()..color=Colors.white38..strokeWidth=.6;for(var i=1;i<6;i++){canvas.drawLine(Offset(size.width*i/6,0),Offset(size.width*i/6,size.height),paint);canvas.drawLine(Offset(0,size.height*i/6),Offset(size.width,size.height*i/6),paint);}}
    for(final raw in project['layers'] as List){
      final l=Map<String,dynamic>.from(raw as Map);
      if(l['id']!=selected||l['base']==true||l['cell']==true)continue;
      final r=layerRect(l,size);
      canvas.drawRect(r.deflate(1),Paint()..color=const Color(0xff80c4ff)..style=PaintingStyle.stroke..strokeWidth=1.5);
      for(final pt in [r.topLeft,r.topRight,r.bottomLeft,r.bottomRight])canvas.drawCircle(pt,3,Paint()..color=Colors.white);
    }
  }
  @override bool shouldRepaint(covariant EditorPainter oldDelegate)=>true;
}
