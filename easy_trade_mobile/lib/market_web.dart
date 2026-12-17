import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

class EgyptMarket extends StatelessWidget {
  final String panel;
  const EgyptMarket({super.key, this.panel=''});
  @override
  Widget build(BuildContext context) => HtmlElementView.fromTagName(
    tagName: 'iframe',
    onElementCreated: (element) {
      final frame = element as web.HTMLIFrameElement;
      frame.title = 'Egyptian Exchange prices, charts and news';
      frame.style.cssText = 'width:100%;height:100%;border:0;display:block';
      frame.src = 'assets/assets/egypt.html#$panel';
    },
  );
}

class OnlineMarket extends StatelessWidget {
  const OnlineMarket({super.key});
  @override
  Widget build(BuildContext context)=>HtmlElementView.fromTagName(
    tagName:'iframe',
    onElementCreated:(element){
      final f=element as web.HTMLIFrameElement;
      f.title='Online Egyptian market via EGX.news';
      f.style.cssText='width:100%;height:100%;border:0;display:block';
      f.setAttribute('sandbox','allow-scripts allow-same-origin allow-popups allow-forms allow-popups-to-escape-sandbox');
      f.src='https://www.egx.news/en';
    });
}
