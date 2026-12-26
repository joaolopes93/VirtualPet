import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'game.dart';

/// The partner monster inside its "digital world". Changing [cheer] makes it jump.
class PetView extends StatefulWidget {
  const PetView({super.key, required this.game, this.cheer = 0, this.height = 270});
  final Game game;
  final int cheer;
  final double height;

  @override
  State<PetView> createState() => _PetViewState();
}

class _PetViewState extends State<PetView> with TickerProviderStateMixin {
  late final AnimationController _idle =
      AnimationController(vsync: this, duration: const Duration(seconds: 3))..repeat();
  late final AnimationController _jump =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1200));

  @override
  void didUpdateWidget(PetView old) {
    super.didUpdateWidget(old);
    if (old.cheer != widget.cheer) _jump.forward(from: 0);
  }

  @override
  void dispose() {
    _idle.dispose();
    _jump.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final game = widget.game;
    final size = widget.height * 0.9;
    final asset = game.stage == 0 ? 'baby' : '${game.line}_${game.stage}';
    final monster = SizedBox(
      width: size * 200 / 220,
      height: size,
      child: Stack(fit: StackFit.expand, children: [
        SvgPicture.asset('assets/monsters/$asset.svg'),
        for (final slot in const ['feet', 'neck', 'face', 'head'])
          if (game.equipped[slot] != null) SvgPicture.asset('assets/items/${game.equipped[slot]}.svg'),
      ]),
    );

    // device-like frame
    return Container(
      height: widget.height,
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(colors: [Color(0xFFFFA62B), Color(0xFFE8492A)]),
        boxShadow: const [BoxShadow(color: Color(0x66FF7A1A), blurRadius: 18)],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: CustomPaint(
          painter: _WorldPainter(game.equipped['background'] ?? 'park'),
          child: Center(
            child: AnimatedBuilder(
              animation: Listenable.merge([_idle, _jump]),
              child: monster,
              builder: (_, child) {
                final breathe = sin(_idle.value * 2 * pi) * 3;
                final hop = sin(_jump.value * pi * 3).abs() * 26;
                return Transform.translate(offset: Offset(0, breathe - hop), child: child);
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _WorldPainter extends CustomPainter {
  _WorldPainter(this.zone);
  final String zone;

  @override
  void paint(Canvas canvas, Size size) {
    final colors = zone == 'beach'
        ? const [Color(0xFF0B6E99), Color(0xFF5FD0C5), Color(0xFFFFD98A)]
        : zone == 'night'
            ? const [Color(0xFF05071A), Color(0xFF241A5C), Color(0xFFFF4FD8)]
            : const [Color(0xFF0E1E4A), Color(0xFF1C5C8C), Color(0xFF39F0B0)];
    final horizon = size.height * 0.7;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [colors[0], colors[1]],
        ).createShader(Offset.zero & size),
    );
    final line = Paint()
      ..color = colors[2]
      ..strokeWidth = 1.2;
    canvas.drawLine(Offset(0, horizon), Offset(size.width, horizon), line);
    // perspective grid
    for (var i = -8; i <= 8; i++) {
      canvas.drawLine(Offset(size.width / 2 + i * 22.0, horizon), Offset(size.width / 2 + i * 80.0, size.height), line);
    }
    for (var y = horizon + 8, gap = 10.0; y < size.height; y += gap, gap *= 1.45) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    }
    final dot = Paint()..color = const Color(0x99FFFFFF);
    for (var i = 0; i < 24; i++) {
      canvas.drawRect(Rect.fromLTWH((i * 97.0) % size.width, (i * 41.0) % (horizon - 10), 3, 3), dot);
    }
  }

  @override
  bool shouldRepaint(_WorldPainter old) => old.zone != zone;
}
