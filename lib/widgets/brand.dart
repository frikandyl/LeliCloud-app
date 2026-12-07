import 'package:flutter/material.dart';

import '../theme.dart';

/// Het LeliCloud-logo (wolk in lagen + woordmerk "lelicloud"), zoals op de website.
/// [size] is de hoogte van het logo in punten.
class Brand extends StatelessWidget {
  final double size;
  final String? subtitle;
  const Brand({super.key, this.size = 24, this.subtitle});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    // Het logobestand is 481 × 96; het woordmerk begint op 36,2% van de breedte.
    final height = size * 1.6;
    final width = height * 481 / 96;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Image.asset(dark ? 'assets/logo-dark.png' : 'assets/logo-light.png', height: height, width: width, fit: BoxFit.contain),
      if (subtitle != null)
        Padding(
          padding: EdgeInsets.only(left: width * 0.362, top: 4),
          child: Text(subtitle!, style: TextStyle(fontFamily: 'monospace', fontSize: size * 0.42, color: dark ? LC.cyan : LC.blue)),
        ),
    ]);
  }
}
