import 'palette.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'models.dart';

class AssistantPanel extends StatefulWidget {
  final AppSettings settings;
  final String summary;
  const AssistantPanel({super.key,required this.settings,required this.summary});
  @override
  State<AssistantPanel> createState()=>_AssistantPanelState();
}
class _AssistantPanelState extends State<AssistantPanel> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  final input=TextEditingController();
  final messages=<Map<String,String>>[];
  bool busy=false;
  String? error;
  @override
  void dispose(){input.dispose();super.dispose();}

  Future<void> send() async {
    final question=input.text.trim();
    if(busy || question.isEmpty) return;
    final s=widget.settings;
    setState(() {busy=true;error=null;});
    try {
      final response=await http.post(
        Uri.parse(s.proxyUrl.replaceFirst(RegExp(r'/+$'),'')+'/api/chat'),
        headers:{'Content-Type':'application/json',if(s.apiToken.isNotEmpty)'Authorization':'Bearer ${s.apiToken}'},
        body:jsonEncode({'question':question,'history':messages,'summary':widget.summary}),
      ).timeout(const Duration(seconds:45));
      if(!mounted)return;
      if(response.statusCode!=200){
        error=switch(response.statusCode){
          401=>'Check your proxy token in Settings.',
          503=>'Set GEMINI_API_KEY on the server to enable chat.',
          _=>'Chat unavailable (HTTP ${response.statusCode}). Try again.'
        };
        return;
      }
      final reply=jsonDecode(utf8.decode(response.bodyBytes))['reply'] as String;
      messages.addAll([{'role':'user','text':question},{'role':'model','text':reply}]);
      if(messages.length>12)messages.removeRange(0,2);
      input.clear();
    }catch(_){error='Cannot reach chat. Check the proxy address and try again.';}
    finally{if(mounted)setState((){busy=false;});}
  }
  @override
  Widget build(BuildContext context){
    super.build(context);
    final accent=Theme.of(context).colorScheme.primary;
    return DecoratedBox(decoration:BoxDecoration(
      gradient:const LinearGradient(colors:[Palette.pink,Palette.surfaceAlt,Palette.surface],begin:Alignment.topLeft,end:Alignment.bottomRight),
      borderRadius:BorderRadius.circular(22)),
      child:Padding(padding:const EdgeInsets.all(16),child:Column(
        crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Row(children:[Icon(Icons.auto_awesome,color:accent),const SizedBox(width:10),
            const Expanded(child:Text('Market assistant',style:TextStyle(fontWeight:FontWeight.bold,fontSize:19))),
            IconButton(tooltip:'Clear conversation',onPressed:busy?null:()=>setState((){messages.clear();input.clear();error=null;}),icon:const Icon(Icons.restart_alt))]),
          Text(widget.summary.isEmpty?'General chat • Analyze a chart below to discuss it.':'Using your latest chart analysis',style:TextStyle(color:accent)),
          const SizedBox(height:8),
          const Text('Gemini receives up to six recent exchanges and any chart summary. A new analysis resets chat. Verify answers independently.',style:TextStyle(fontSize:12,height:1.45)),
          if(messages.isEmpty) Wrap(spacing:8,children:[
            for(final q in ['Explain VWAP','What could invalidate this setup?'])
              ActionChip(label:Text(q),onPressed:busy?null:(){input.text=q;})]),
          for(final msg in messages) Container(
            margin:const EdgeInsets.only(top:10),padding:const EdgeInsets.all(12),
            decoration:BoxDecoration(color:msg['role']=='user'?Palette.surfaceAlt:Palette.bg,borderRadius:BorderRadius.circular(14)),
            child:SelectableText((msg['role']=='user'?'You  •  ':'AI  •  ')+msg['text']!,style:const TextStyle(height:1.45))),
          const SizedBox(height:12),
          if(busy)const LinearProgressIndicator(),
          if(error!=null) Text(error!,style:TextStyle(color:Theme.of(context).colorScheme.error)),
          TextField(controller:input,enabled:!busy,maxLength:1500,minLines:1,maxLines:4,
            decoration:InputDecoration(labelText:'Ask a question',suffixIcon:IconButton(tooltip:'Send',onPressed:busy?null:send,icon:Icon(Icons.arrow_circle_up,color:accent,size:32)))),
        ])));
  }
}
