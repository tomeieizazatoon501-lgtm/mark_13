import 'package:flutter/widgets.dart';

Widget buildAnimatedGif(String assetName, {BoxFit fit = BoxFit.contain}) {
  return Image.asset(assetName, fit: fit);
}
