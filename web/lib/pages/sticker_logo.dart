import 'dart:convert';

import 'package:flutter/material.dart';

import 'sticker_data.dart';

/// Survey System sticker logo with the app name next to it.
/// Use it anywhere: StickerLogo(), StickerLogo(size: 32, fontSize: 15),
/// or StickerLogo(showText: false) for the sticker only.
class StickerLogo extends StatelessWidget {
  const StickerLogo({
    super.key,
    this.size = 44,
    this.fontSize = 18,
    this.showText = true,
    this.textColor = const Color(0xFF111827),
  });

  final double size;
  final double fontSize;
  final bool showText;
  final Color textColor;

  // Decoded once and reused.
  static final _bytes = base64Decode(stickerBase64);

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.memory(
          _bytes,
          width: size,
          height: size,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
          gaplessPlayback: true,
        ),
        if (showText) ...[
          const SizedBox(width: 8),
          Text(
            'Survey System',
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: FontWeight.w800,
              color: textColor,
            ),
          ),
        ],
      ],
    );
  }
}
