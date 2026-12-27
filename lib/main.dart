import 'dart:convert';
import 'dart:async';
import 'dart:math' as math;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() => runApp(const NodeFlowApp());

class FlowNode {
  FlowNode({required this.id, required this.x, required this.y, this.w=220, this.h=130, this.title='Новая нода', this.text='', this.color=0, this.type='note', this.group='', this.imageData=''});
  String id, title, text, type, group, imageData;
  double x, y, w, h;
  int color;
  Map<String,dynamic> toJson()=>{'id':id,'x':x,'y':y,'w':w,'h':h,'title':title,'text':text,'color':color,'type':type,'group':group,'image_data':imageData};
  factory FlowNode.fromJson(Map<String,dynamic> j)=>FlowNode(
    id:'${j['id']}', x:(j['x'] as num?)?.toDouble()??80, y:(j['y'] as num?)?.toDouble()??80,
    w:(j['w'] as num?)?.toDouble()??220, h:(j['h'] as num?)?.toDouble()??130,
    title:'${j['title']??'Новая нода'}', text:'${j['text']??''}', color:(j['color'] as num?)?.toInt()??0, type:'${j['type']??'note'}', group:'${j['group']??''}', imageData:'${j['image_data']??''}');
}
class FlowEdge {
  FlowEdge(this.from,this.to,{this.label='',this.kind='normal'});
  String from,to,label,kind;
  Map<String,dynamic> toJson()=>{'from':from,'to':to,'label':label,'kind':kind};
}

class NodeFlowApp extends StatelessWidget {
  const NodeFlowApp({super.key});
  @override Widget build(BuildContext context)=>MaterialApp(
    debugShowCheckedModeBanner:false, title:'NodeFlow',
    theme:ThemeData.dark(useMaterial3:true).copyWith(
      scaffoldBackgroundColor:const Color(0xff0b1020),
      colorScheme:const ColorScheme.dark(primary:Color(0xff70a5ff),surface:Color(0xff111a2d))),
    home:const EditorPage());
}

class EditorPage extends StatefulWidget { const EditorPage({super.key}); @override State<EditorPage> createState()=>_EditorPageState(); }
class _EditorPageState extends State<EditorPage> {
  static const _draftKey='nodeflow.autosave.v1';
  Timer? _saveTimer;
  bool _restoring=false;
  final _undo=<String>[], _redo=<String>[];
  final nodes=<FlowNode>[], edges=<FlowEdge>[];
  static const palette=[Color(0xff1b2942),Color(0xff1d3b36),Color(0xff34294b),Color(0xff493522),Color(0xff492b35),Color(0xff30394a)];
  Offset camera=Offset.zero, startFocal=Offset.zero, startCamera=Offset.zero, startNode=Offset.zero;
  double zoom=1, startW=0, startH=0, startZoom=1;
  String? selectedNode, linkFrom, movingId;
  int? selectedEdge;
  bool resizing=false, panning=false, pinching=false;
  int counter=1;

  @override void initState(){super.initState();_restoreDraft();}
  @override void dispose(){_saveTimer?.cancel();super.dispose();}
  Map<String,dynamic> _projectJson()=>{'format':'NodeFlow','schema_version':1,'project':'Моя схема','nodes':nodes.map((n)=>n.toJson()).toList(),'connections':edges.map((e)=>e.toJson()).toList()};
  void _scheduleAutosave(){
    if(_restoring)return;
    _saveTimer?.cancel();
    _saveTimer=Timer(const Duration(milliseconds:450),()async{
      try{final prefs=await SharedPreferences.getInstance();await prefs.setString(_draftKey,jsonEncode(_projectJson()));}catch(_){}
    });
  }
  void _rememberUndo(){
    _undo.add(jsonEncode(_projectJson()));
    if(_undo.length>40)_undo.removeAt(0);
    _redo.clear();
  }
  void _applyHistory(String raw){
    try{
      final j=jsonDecode(raw) as Map<String,dynamic>;
      final ns=(j['nodes'] as List? ?? []).map((v)=>FlowNode.fromJson(Map<String,dynamic>.from(v))).toList();
      final ids=ns.map((n)=>n.id).toSet();
      final es=(j['connections'] as List? ?? []).map((v)=>Map<String,dynamic>.from(v))
        .where((e)=>ids.contains('${e['from']}')&&ids.contains('${e['to']}'))
        .map((e)=>FlowEdge('${e['from']}','${e['to']}',label:'${e['label']??''}',kind:'${e['kind']??'normal'}')).toList();
      setState((){nodes..clear()..addAll(ns);edges..clear()..addAll(es);selectedNode=null;selectedEdge=null;linkFrom=null;counter=ns.length+1;});
      _scheduleAutosave();
    }catch(_){}
  }
  void undo(){
    if(_undo.isEmpty)return;
    _redo.add(jsonEncode(_projectJson()));
    _applyHistory(_undo.removeLast());
  }
  void redo(){
    if(_redo.isEmpty)return;
    _undo.add(jsonEncode(_projectJson()));
    _applyHistory(_redo.removeLast());
  }
  Future<void> _restoreDraft()async{
    _restoring=true;
    try{
      final prefs=await SharedPreferences.getInstance();
      final raw=prefs.getString(_draftKey);
      if(raw==null||raw.isEmpty){_restoring=false;return;}
      final j=jsonDecode(raw) as Map<String,dynamic>;
      final ns=(j['nodes'] as List? ?? []).map((v)=>FlowNode.fromJson(Map<String,dynamic>.from(v))).toList();
      final ids=ns.map((n)=>n.id).toSet();
      final es=(j['connections'] as List? ?? []).map((v)=>Map<String,dynamic>.from(v))
        .where((e)=>ids.contains('${e['from']}')&&ids.contains('${e['to']}'))
        .map((e)=>FlowEdge('${e['from']}','${e['to']}',label:'${e['label']??''}',kind:'${e['kind']??'normal'}')).toList();
      if(!mounted)return;
      setState((){nodes..clear()..addAll(ns);edges..clear()..addAll(es);counter=ns.length+1;});
    }catch(_){}
    _restoring=false;
  }

  Offset world(Offset p)=>(p-camera)/zoom;
  FlowNode? node(String? id){for(final n in nodes){if(n.id==id)return n;}return null;}
  Future<void> addImageNode() async {
    final picked=await FilePicker.platform.pickFiles(type:FileType.image,withData:true);
    if(picked==null)return;
    final file=picked.files.single, bytes=file.bytes;
    if(bytes==null||bytes.isEmpty)return;
    if(bytes.length>8*1024*1024){
      if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Изображение слишком большое. Максимум — 8 МБ.')));
      return;
    }
    _rememberUndo();
    final p=world(const Offset(170,220));
    setState((){
      final id='${counter++}';
      nodes.add(FlowNode(id:id,x:p.dx,y:p.dy,w:260,h:230,title:file.name.isEmpty?'Изображение':file.name,type:'image',imageData:base64Encode(bytes)));
      selectedNode=id;selectedEdge=null;
    });
    _scheduleAutosave();
  }
  void addNode(){_rememberUndo();final p=world(const Offset(170,220));setState((){final id='${counter++}';nodes.add(FlowNode(id:id,x:p.dx,y:p.dy));selectedNode=id;selectedEdge=null;});_scheduleAutosave();}
  void deleteSelected(){if(selectedNode==null&&selectedEdge==null)return;_rememberUndo();setState((){
    if(selectedEdge!=null && selectedEdge!<edges.length){edges.removeAt(selectedEdge!);selectedEdge=null;}
    else if(selectedNode!=null){nodes.removeWhere((n)=>n.id==selectedNode);edges.removeWhere((e)=>e.from==selectedNode||e.to==selectedNode);selectedNode=null;}
  });_scheduleAutosave();}
  void portTap(FlowNode n,bool output){
    if(linkFrom!=null&&linkFrom!=n.id)_rememberUndo();
    setState((){
      if(output){linkFrom=n.id;selectedNode=n.id;selectedEdge=null;}
      else if(linkFrom!=null && linkFrom!=n.id){
        if(!edges.any((e)=>e.from==linkFrom&&e.to==n.id))edges.add(FlowEdge(linkFrom!,n.id));
        linkFrom=null;
      } else {selectedNode=n.id;selectedEdge=null;}
    });
    _scheduleAutosave();
  }
  Future<void> editNode(FlowNode n) async {
    final t=TextEditingController(text:n.title), d=TextEditingController(text:n.text);
    var type=n.type;
    final ok=await showDialog<bool>(context:context,builder:(c)=>StatefulBuilder(builder:(c,setDialog)=>AlertDialog(
      title:const Text('Нода'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(controller:t,decoration:const InputDecoration(labelText:'Заголовок')),
        TextField(controller:d,minLines:3,maxLines:8,decoration:const InputDecoration(labelText:'Описание')),
        const SizedBox(height:12),
        DropdownButtonFormField<String>(value:type,decoration:const InputDecoration(labelText:'Тип ноды'),items:const [
          DropdownMenuItem(value:'note',child:Text('Заметка')),
          DropdownMenuItem(value:'task',child:Text('Задача')),
          DropdownMenuItem(value:'question',child:Text('Вопрос')),
          DropdownMenuItem(value:'condition',child:Text('Условие')),
          DropdownMenuItem(value:'result',child:Text('Результат')),
          DropdownMenuItem(value:'error',child:Text('Проблема / ошибка')),
          DropdownMenuItem(value:'image',child:Text('Изображение')),
        ],onChanged:(v){if(v!=null)setDialog(()=>type=v);}),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Отмена')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Сохранить'))],
    ),),);
    if(ok==true){setState((){n.title=t.text;n.text=d.text;n.type=type;});_scheduleAutosave();}
  }
  Future<void> editEdge(int i) async {
    final e=edges[i], t=TextEditingController(text:e.label);
    var kind=e.kind;
    final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(
      title:const Text('Связь'),
      content:Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(controller:t,decoration:const InputDecoration(labelText:'Подпись стрелки')),
        const SizedBox(height:8),DropdownButtonFormField<String>(value:kind,decoration:const InputDecoration(labelText:'Тип'),items:const [
          DropdownMenuItem(value:'normal',child:Text('Обычная')),DropdownMenuItem(value:'optional',child:Text('Пунктирная')),
          DropdownMenuItem(value:'problem',child:Text('Проблема / ошибка')),DropdownMenuItem(value:'both',child:Text('Двусторонняя'))],
          onChanged:(v){if(v!=null)kind=v;}),
      ]),
      actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Отмена')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Сохранить'))]));
    if(ok==true){setState((){e.label=t.text;selectedEdge=i;selectedNode=null;});_scheduleAutosave();}
  }

  Future<void> groupNodes() async {
    if(nodes.length<2)return;
    final chosen=<String>{if(selectedNode!=null)selectedNode!};
    final name=TextEditingController();
    final ok=await showDialog<bool>(context:context,builder:(c)=>StatefulBuilder(builder:(c,setDialog)=>AlertDialog(
      title:const Text('Группа нод'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(controller:name,decoration:const InputDecoration(labelText:'Название группы')),
        const SizedBox(height:8),
        ...nodes.map((n)=>CheckboxListTile(dense:true,contentPadding:EdgeInsets.zero,value:chosen.contains(n.id),title:Text(n.title),onChanged:(v)=>setDialog(()=>v==true?chosen.add(n.id):chosen.remove(n.id)))),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Отмена')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Сгруппировать'))])));
    if(ok==true&&chosen.length>=2&&name.text.trim().isNotEmpty){
      _rememberUndo();
      setState((){for(final n in nodes){if(chosen.contains(n.id))n.group=name.text.trim();}});
      _scheduleAutosave();
    }
  }
  void ungroupSelected(){
    final n=node(selectedNode);if(n==null||n.group.isEmpty)return;
    final g=n.group;_rememberUndo();
    setState((){for(final item in nodes){if(item.group==g)item.group='';}});
    _scheduleAutosave();
  }
  Future<void> colors() async {
    final n=node(selectedNode); if(n==null)return;
    final v=await showModalBottomSheet<int>(context:context,builder:(c)=>SafeArea(child:Wrap(
      children:List.generate(palette.length,(i)=>InkWell(onTap:()=>Navigator.pop(c,i),child:Container(width:56,height:56,margin:const EdgeInsets.all(12),decoration:BoxDecoration(color:palette[i],borderRadius:BorderRadius.circular(10),border:Border.all(color:Colors.white54))))))));
    if(v!=null){_rememberUndo();setState(()=>n.color=v);_scheduleAutosave();}
  }
  Future<void> saveProjectFile() async {
    final bytes=utf8.encode(const JsonEncoder.withIndent('  ').convert(_projectJson()));
    await Share.shareXFiles([XFile.fromData(bytes,name:'nodeflow-project.nodeflow',mimeType:'application/json')],text:'NodeFlow project file');
  }
  Future<void> openProjectFile() async {
    final picked=await FilePicker.platform.pickFiles(type:FileType.custom,allowedExtensions:['nodeflow','json'],withData:true);
    if(picked==null)return;
    try{
      final bytes=picked.files.single.bytes;
      if(bytes==null||bytes.isEmpty)throw const FormatException('Не удалось прочитать файл.');
      final decoded=jsonDecode(utf8.decode(bytes));
      if(decoded is! Map<String,dynamic>||decoded['format']!='NodeFlow')throw const FormatException('Это не файл проекта NodeFlow.');
      if(decoded['schema_version'] is num && (decoded['schema_version'] as num)>1)throw const FormatException('Файл создан более новой версией NodeFlow. Обновите приложение.');
      if(decoded['nodes'] is! List)throw const FormatException('В файле отсутствует список нод.');
      final ns=(decoded['nodes'] as List).map((v)=>FlowNode.fromJson(Map<String,dynamic>.from(v as Map))).toList();
      final ids=ns.map((n)=>n.id).toSet();
      final es=(decoded['connections'] as List? ?? []).map((v)=>Map<String,dynamic>.from(v as Map))
        .where((e)=>ids.contains('${e['from']}')&&ids.contains('${e['to']}'))
        .map((e)=>FlowEdge('${e['from']}','${e['to']}',label:'${e['label']??''}',kind:'${e['kind']??'normal'}')).toList();
      _rememberUndo();
      setState((){nodes..clear()..addAll(ns);edges..clear()..addAll(es);selectedNode=null;selectedEdge=null;linkFrom=null;counter=ns.length+1;});
      _scheduleAutosave();
      if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Открыт файл: ${picked.files.single.name}')));
    }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Не удалось открыть файл: $e')));}
  }
  void wheelZoom(PointerSignalEvent event){
    if(event is! PointerScrollEvent)return;
    final oldZoom=zoom;
    // Wheel up zooms in; wheel down zooms out, anchored at the cursor.
    final factor=math.exp(-event.scrollDelta.dy*0.0015);
    final nextZoom=(oldZoom*factor).clamp(0.3,3.0).toDouble();
    if(nextZoom==oldZoom)return;
    final focal=event.localPosition;
    setState((){
      zoom=nextZoom;
      camera=focal-(focal-camera)*(nextZoom/oldZoom);
    });
    _scheduleAutosave();
  }

  void gestureStart(ScaleStartDetails d){
    startFocal=d.localFocalPoint;startCamera=camera;startZoom=zoom;pinching=d.pointerCount>1;
    movingId=null;resizing=false;panning=false;
    if(pinching){panning=true;return;}
    final p=world(d.localFocalPoint);
    // Ports have priority over node body.
    for(final n in nodes.reversed){
      final cy=n.y+n.h/2;
      if((p-Offset(n.x+n.w,cy)).distance<18){portTap(n,true);return;}
      if((p-Offset(n.x,cy)).distance<18){portTap(n,false);return;}
    }
    for(final n in nodes.reversed){
      final r=Rect.fromLTWH(n.x,n.y,n.w,n.h);
      if(r.contains(p)){
        _rememberUndo();selectedNode=n.id;selectedEdge=null;
        if(Rect.fromLTWH(r.right-25,r.bottom-25,25,25).contains(p)){resizing=true;startW=n.w;startH=n.h;}
        else{movingId=n.id;startNode=Offset(n.x,n.y);}
        setState((){});return;
      }
    }
    // Tapping near a connector selects it for edit/delete.
    final hit=hitEdge(p);
    if(hit!=null){selectedEdge=hit;selectedNode=null;setState((){});return;}
    selectedNode=null;selectedEdge=null;panning=true;setState((){});
  }
  int? hitEdge(Offset p){
    for(var i=edges.length-1;i>=0;i--){
      final e=edges[i],a=node(e.from),b=node(e.to);if(a==null||b==null)continue;
      final s=Offset(a.x+a.w,a.y+a.h/2),t=Offset(b.x,b.y+b.h/2);
      final dx=math.max(45.0,(t.dx-s.dx).abs()*.45).toDouble();
      Offset bez(double q){final u=1-q;return s*(u*u*u)+Offset(s.dx+dx,s.dy)*(3*u*u*q)+Offset(t.dx-dx,t.dy)*(3*u*q*q)+t*(q*q*q);}
      for(var k=0;k<=30;k++){if((p-bez(k/30)).distance<12)return i;}
    }return null;
  }
  void gestureUpdate(ScaleUpdateDetails d){
    if(d.pointerCount>1 || pinching){
      final factor=d.scale;
      zoom=(startZoom*factor).clamp(.3,3.0).toDouble();
      final f=d.localFocalPoint;
      camera=f-(f-startCamera)*(zoom/startZoom);
      setState((){});return;
    }
    final delta=(d.localFocalPoint-startFocal)/zoom;
    if(movingId!=null){final n=node(movingId);if(n!=null){n.x=startNode.dx+delta.dx;n.y=startNode.dy+delta.dy;}}
    else if(resizing && selectedNode!=null){final n=node(selectedNode);if(n!=null){n.w=(startW+delta.dx).clamp(150,650).toDouble();n.h=(startH+delta.dy).clamp(90,600).toDouble();}}
    else if(panning){camera=startCamera+(d.localFocalPoint-startFocal);}
    setState((){});_scheduleAutosave();
  }
  void gestureEnd(ScaleEndDetails d){movingId=null;resizing=false;panning=false;pinching=false;_scheduleAutosave();}
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('NodeFlow',style:TextStyle(fontWeight:FontWeight.bold)),actions:[
      IconButton(tooltip:'Отменить',onPressed:_undo.isEmpty?null:undo,icon:const Icon(Icons.undo)),
      IconButton(tooltip:'Повторить',onPressed:_redo.isEmpty?null:redo,icon:const Icon(Icons.redo)),
      IconButton(tooltip:'Добавить ноду',onPressed:addNode,icon:const Icon(Icons.add_box_outlined)),
      IconButton(tooltip:'Добавить ноду с изображением',onPressed:addImageNode,icon:const Icon(Icons.image_outlined)),
      IconButton(tooltip:'Цвет ноды',onPressed:colors,icon:const Icon(Icons.palette_outlined)),
      PopupMenuButton<String>(tooltip:'Группы',onSelected:(v){if(v=='group')groupNodes();if(v=='ungroup')ungroupSelected();},itemBuilder:(_)=>[const PopupMenuItem(value:'group',child:Text('Создать группу нод')),PopupMenuItem(value:'ungroup',enabled:node(selectedNode)?.group.isNotEmpty==true,child:const Text('Разгруппировать выбранную'))],icon:const Icon(Icons.folder_copy_outlined)),
      IconButton(tooltip:'Редактировать',onPressed:selectedNode==null?null:()=>editNode(node(selectedNode)!),icon:const Icon(Icons.edit_outlined)),
      IconButton(tooltip:'Удалить выбранное',onPressed:deleteSelected,icon:const Icon(Icons.delete_outline)),
      PopupMenuButton<String>(onSelected:(v){if(v=='save')saveProjectFile();if(v=='open')openProjectFile();if(v=='edge'&&selectedEdge!=null)editEdge(selectedEdge!);},itemBuilder:(_)=>[
        const PopupMenuItem(value:'save',child:Text('Сохранить / передать файл .nodeflow')),const PopupMenuItem(value:'open',child:Text('Открыть файл .nodeflow / .json')),
        PopupMenuItem(value:'edge',enabled:selectedEdge!=null,child:const Text('Редактировать стрелку'))]),
    ]),
    body:Listener(onPointerSignal:wheelZoom,child:GestureDetector(behavior:HitTestBehavior.opaque,onScaleStart:gestureStart,onScaleUpdate:gestureUpdate,onScaleEnd:gestureEnd,
      child:Stack(fit:StackFit.expand,children:[
        CustomPaint(size:Size.infinite,painter:GraphPainter(nodes,edges,camera,zoom,selectedNode,selectedEdge,linkFrom,palette)),
        ...nodes.where((n)=>n.type=='image'&&n.imageData.isNotEmpty).map((n)=>Positioned(
          left:camera.dx+(n.x+8)*zoom,top:camera.dy+(n.y+48)*zoom,
          width:math.max(1.0,(n.w-16)*zoom),height:math.max(1.0,(n.h-56)*zoom),
          child:IgnorePointer(child:ClipRRect(borderRadius:BorderRadius.circular(5*zoom),child:Image.memory(
            base64Decode(n.imageData),fit:BoxFit.cover,
            errorBuilder:(context,error,stack)=>const Center(child:Icon(Icons.broken_image_outlined)),
          ))),
        )),
      ]))),
    bottomNavigationBar:SafeArea(child:Padding(padding:const EdgeInsets.symmetric(horizontal:8,vertical:7),child:Text(
      linkFrom!=null?'Связь: нажми на входной порт целевой ноды':'Один палец: двигай ноду или пустое поле • Два пальца: панорама/масштаб • Потяни угол ноды: размер',
      textAlign:TextAlign.center,style:const TextStyle(color:Colors.white60,fontSize:11)))));
}

class GraphPainter extends CustomPainter {
  GraphPainter(this.nodes,this.edges,this.camera,this.zoom,this.selectedNode,this.selectedEdge,this.linkFrom,this.palette);
  final List<FlowNode> nodes;final List<FlowEdge> edges;final Offset camera;final double zoom;
  final String? selectedNode,linkFrom;final int? selectedEdge;final List<Color> palette;
  @override void paint(Canvas canvas,Size size){
    canvas.drawColor(const Color(0xff0b1020),BlendMode.src);
    final step=22*zoom, dot=Paint()..color=const Color(0xff263550);
    if(step>5){for(double x=camera.dx%step;x<size.width;x+=step)for(double y=camera.dy%step;y<size.height;y+=step)canvas.drawCircle(Offset(x,y),1,dot);}
    canvas.save();canvas.translate(camera.dx,camera.dy);canvas.scale(zoom);
    for(var i=0;i<edges.length;i++){
      final e=edges[i],a=nodes.where((n)=>n.id==e.from).firstOrNull,b=nodes.where((n)=>n.id==e.to).firstOrNull;if(a==null||b==null)continue;
      final s=Offset(a.x+a.w,a.y+a.h/2),t=Offset(b.x,b.y+b.h/2),dx=math.max(45.0,(t.dx-s.dx).abs()*.45).toDouble();
      final path=Path()..moveTo(s.dx,s.dy)..cubicTo(s.dx+dx,s.dy,t.dx-dx,t.dy,t.dx,t.dy);
      final c=selectedEdge==i?const Color(0xffffbd69):(e.kind=='problem'?const Color(0xfff07878):const Color(0xff80aaf0));
      final paint=Paint()..color=c..style=PaintingStyle.stroke..strokeWidth=selectedEdge==i?4:2.5;
      if(e.kind=='optional'){
        final samples=<Offset>[];
        for(var q=0;q<=40;q++){final u=q/40, v=1-u;samples.add(Offset(s.dx*v*v*v+3*(s.dx+dx)*v*v*u+3*(t.dx-dx)*v*u*u+t.dx*u*u*u,s.dy*v*v*v+3*s.dy*v*v*u+3*t.dy*v*u*u+t.dy*u*u*u));}
        for(var q=0;q<samples.length-1;q+=2){canvas.drawLine(samples[q],samples[q+1],paint);}
      } else {canvas.drawPath(path,paint);}
      void arrow(Offset p,double angle){final q=Path()..moveTo(p.dx,p.dy)..lineTo(p.dx-12*math.cos(angle-.45),p.dy-12*math.sin(angle-.45))..lineTo(p.dx-12*math.cos(angle+.45),p.dy-12*math.sin(angle+.45))..close();canvas.drawPath(q,Paint()..color=c);}
      arrow(t,math.atan2(t.dy-s.dy,t.dx-s.dx));
      if(e.kind=='both')arrow(s,math.atan2(s.dy-t.dy,s.dx-t.dx));
      if(e.label.isNotEmpty)_drawText(canvas,e.label,Offset((s.dx+t.dx)/2,(s.dy+t.dy)/2-14),12,Colors.white);
    }
    for(final n in nodes){
      final r=Rect.fromLTWH(n.x,n.y,n.w,n.h),rr=RRect.fromRectAndRadius(r,const Radius.circular(12));
      canvas.drawRRect(rr,Paint()..color=palette[n.color.clamp(0,palette.length-1).toInt()]);
      final borderPaint=Paint()..color=(selectedNode==n.id?const Color(0xff70a5ff):const Color(0xff405371));
      borderPaint..style=PaintingStyle.stroke..strokeWidth=selectedNode==n.id?2.5:1;
      canvas.drawRRect(rr,borderPaint);
      canvas.drawCircle(Offset(r.left,r.center.dy),6,Paint()..color=const Color(0xff9bd8bd));
      canvas.drawCircle(Offset(r.right,r.center.dy),6,Paint()..color=const Color(0xff80aaff));
      final typeLabel={'note':'ЗАМЕТКА','task':'ЗАДАЧА','question':'ВОПРОС','condition':'УСЛОВИЕ','result':'РЕЗУЛЬТАТ','error':'ОШИБКА','image':'ИЗОБРАЖЕНИЕ'}[n.type]??'ЗАМЕТКА';
      _drawText(canvas,typeLabel+(n.group.isNotEmpty?' • ${n.group}':''),Offset(r.left+14,r.top+9),9,const Color(0xff9db9e8),bold:true,maxWidth:r.width-28,maxLines:1);
      _drawText(canvas,n.title,Offset(r.left+14,r.top+24),14,const Color(0xffedf2fb),bold:true,maxWidth:r.width-28);
      if(n.type!='image')_drawText(canvas,n.text,Offset(r.left+14,r.top+49),12,const Color(0xffb9c6d9),maxWidth:r.width-28,maxLines:6);
      if(n.type=='image'&&n.imageData.isEmpty)_drawText(canvas,'Выберите изображение',Offset(r.left+14,r.top+58),12,const Color(0xffb9c6d9),maxWidth:r.width-28);
      canvas.drawLine(Offset(r.right-15,r.bottom),Offset(r.right,r.bottom-15),Paint()..color=const Color(0xff9aaac0)..strokeWidth=2);
      if(linkFrom==n.id)canvas.drawCircle(Offset(r.right,r.center.dy),12,Paint()..color=const Color(0x5570a5ff));
    }
    canvas.restore();
  }
  void _drawText(Canvas c,String s,Offset p,double size,Color color,{bool bold=false,double maxWidth=500,int maxLines=2}){
    final tp=TextPainter(text:TextSpan(text:s,style:TextStyle(color:color,fontSize:size,fontWeight:bold?FontWeight.bold:FontWeight.normal)),textDirection:TextDirection.ltr,maxLines:maxLines,ellipsis:'…')..layout(maxWidth:maxWidth);tp.paint(c,p);
  }
  @override bool shouldRepaint(covariant GraphPainter old)=>true;
}
