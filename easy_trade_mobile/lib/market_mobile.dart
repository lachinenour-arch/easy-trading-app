import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

class EgyptMarket extends StatefulWidget {
  final String panel;
  const EgyptMarket({super.key, this.panel=''});
  @override
  State<EgyptMarket> createState()=>_MarketState();
}
class _MarketState extends State<EgyptMarket> {
  final controller = WebViewController();
  @override
  void initState(){
    super.initState();
    start();
  }
  Future<void> start() async {
    await controller.setJavaScriptMode(JavaScriptMode.unrestricted);
    await controller.setBackgroundColor(const Color(0xfff8f0ea));
    await controller.setNavigationDelegate(NavigationDelegate(onNavigationRequest:(req) async {
      if (!req.isMainFrame || req.url.startsWith('data:') || req.url=='about:blank' ||
          req.url=='https://easytrade.invalid/') return NavigationDecision.navigate;
      final uri=Uri.tryParse(req.url);
      if(uri!=null && uri.scheme=='https'){
        await launchUrl(uri,mode:LaunchMode.externalApplication);
      }
      return NavigationDecision.prevent;
    }));
    final html=await rootBundle.loadString('assets/egypt.html');
    if(mounted) await controller.loadHtmlString(html.replaceFirst('location.hash.slice(1)', jsonEncode(widget.panel)),baseUrl:'https://easytrade.invalid/');
  }
  @override
  Widget build(BuildContext context)=>WebViewWidget(controller:controller);
}

class OnlineMarket extends StatefulWidget {
  const OnlineMarket({super.key});
  @override
  State<OnlineMarket> createState()=>_OnlineState();
}
class _OnlineState extends State<OnlineMarket>{
  final view=WebViewController();
  bool failed=false;
  @override
  void initState(){super.initState();openMarket();}
  Future<void> openMarket() async {
    await view.setJavaScriptMode(JavaScriptMode.unrestricted);
    await view.setNavigationDelegate(NavigationDelegate(
      onWebResourceError:(e){if(e.isForMainFrame==true && mounted)setState(()=>failed=true);},
      onNavigationRequest:(r) async {
        final u=Uri.tryParse(r.url);
        if(!r.isMainFrame || (u!=null && u.scheme=='https' && {'www.egx.news','egx.news'}.contains(u.host)))return NavigationDecision.navigate;
        if(u!=null && u.scheme=='https')await launchUrl(u,mode:LaunchMode.externalApplication);
        return NavigationDecision.prevent;
      }));
    if(mounted)await view.loadRequest(Uri.parse('https://www.egx.news/en'),headers:{'Cache-Control':'no-cache'});
  }
  @override
  Widget build(BuildContext context)=>failed?Center(child:TextButton(onPressed:(){setState(()=>failed=false);openMarket();},child:const Text('Markets unavailable. Retry connection'))):WebViewWidget(controller:view);
}
