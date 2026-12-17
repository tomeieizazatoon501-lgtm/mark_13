import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

Widget buildAnimatedGif(String assetName, {BoxFit fit = BoxFit.contain}) {
  return HtmlElementView.fromTagName(
    tagName: 'img',
    onElementCreated: (element) {
      final image = element as web.HTMLImageElement;
      image
        ..src = Uri.base.resolve('assets/$assetName').toString()
        ..alt = '';
      image.style
        ..width = '100%'
        ..height = '100%'
        ..objectFit = fit == BoxFit.cover ? 'cover' : 'contain'
        ..pointerEvents = 'none';
    },
  );
}
