import 'package:flutter/material.dart';

/// A place medal (F16): a gold, silver or bronze disc with the place number.
/// With [ribbon] it hangs from two ribbon tails in that colour (the medal in
/// a finished player's yard); without, it is the bare disc (the player card's
/// avatar). [size] is the whole square the medal fills.
class PlaceMedal extends StatelessWidget {
  final int place;
  final double size;
  final Color? ribbon;

  const PlaceMedal({
    super.key,
    required this.place,
    required this.size,
    this.ribbon,
  });

  /// Gold, silver, bronze; 4th and later stay bronze (only reachable if a
  /// future mode lets everyone finish).
  static Color metal(int place) => switch (place) {
        1 => const Color(0xFFF2B705),
        2 => const Color(0xFF9EA7AD),
        _ => const Color(0xFFCD7F32),
      };

  /// "1st", "2nd", "3rd", "4th".
  static String ordinal(int n) => switch (n) {
        1 => '1st',
        2 => '2nd',
        3 => '3rd',
        _ => '${n}th',
      };

  @override
  Widget build(BuildContext context) {
    final m = metal(place);
    final light = Color.lerp(m, Colors.white, 0.45)!;
    final deep = Color.lerp(m, Colors.black, 0.3)!;
    final r = ribbon;
    final d = r == null ? size : size * 0.66;
    final border = (d * 0.06).clamp(1.5, 3.0);
    final disc = Container(
      key: const ValueKey('place-medal-disc'),
      width: d,
      height: d,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          center: const Alignment(-0.35, -0.4),
          colors: [light, m, deep],
          stops: const [0, 0.6, 1],
        ),
        border: Border.all(color: Colors.white, width: border),
        boxShadow: [
          BoxShadow(color: deep.withValues(alpha: 0.5), offset: const Offset(0, 2)),
        ],
      ),
      alignment: Alignment.center,
      child: Text(
        '$place',
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w900,
          fontSize: d * 0.46,
          height: 1,
          shadows: [Shadow(color: deep, offset: const Offset(0, 1.5))],
        ),
      ),
    );
    if (r == null) return SizedBox.square(dimension: size, child: disc);
    return SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          // Ribbon tails in the player's colour, behind the disc.
          for (final dx in const [-1.0, 1.0])
            Positioned(
              top: size * 0.02,
              left: size / 2 - size * 0.14 + dx * size * 0.11,
              child: Transform.rotate(
                angle: dx * 0.32,
                child: Container(
                  width: size * 0.28,
                  height: size * 0.5,
                  decoration: BoxDecoration(
                    color: Color.lerp(r, Colors.black, dx > 0 ? 0.15 : 0),
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                ),
              ),
            ),
          Positioned(bottom: 0, child: disc),
        ],
      ),
    );
  }
}
