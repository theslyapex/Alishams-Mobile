import 'package:flutter/material.dart';

/// Loads Icons8 artwork with a local Material fallback for offline/error states.
class Icon8Glyph extends StatelessWidget {
  const Icon8Glyph({
    super.key,
    required this.name,
    this.size = 28,
    this.color = const Color(0xFFB8F36B),
    this.fallback = Icons.auto_awesome_rounded,
  });

  final String name;
  final double size;
  final Color color;
  final IconData fallback;

  String get _hex => color.toARGB32().toRadixString(16).substring(2).toUpperCase();

  @override
  Widget build(BuildContext context) {
    final url = 'https://img.icons8.com/ios/100/$_hex/$name.png';
    return Image.network(
      url,
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      errorBuilder: (context, error, stackTrace) => Icon(fallback, size: size, color: color),
    );
  }
}
