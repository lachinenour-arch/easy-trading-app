import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

class EgyptMarket extends StatefulWidget {
  const EgyptMarket({super.key});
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
    await controller.setBackgroundColor(const Color(0xff190019));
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
    if(mounted) await controller.loadHtmlString(html,baseUrl:'https://easytrade.invalid/');
  }
  @override
  Widget build(BuildContext context)=>WebViewWidget(controller:controller);
}
