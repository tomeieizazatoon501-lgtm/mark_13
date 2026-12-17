import 'package:flutter/widgets.dart';

import 'animated_gif_stub.dart'
    if (dart.library.js_interop) 'animated_gif_web.dart'
    as platform;

class AnimatedGif extends StatelessWidget {
  const AnimatedGif({
    super.key,
    required this.assetName,
    this.fit = BoxFit.contain,
  });

  final String assetName;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    return platform.buildAnimatedGif(assetName, fit: fit);
  }
}
