import 'dart:math';

import 'package:flutter/material.dart';

import 'game.dart';

const lineColors = <String?, Color>{
  null: Color(0xFF82CDBE),
  'walk': Color(0xFF8CC36E),
  'run': Color(0xFFF5A54B),
  'bike': Color(0xFF6EAFEB),
  'sport': Color(0xFFBE8CDC),
};

/// O animal animado. Mudar [cheer] faz o animal saltar de alegria.
class PetView extends StatefulWidget {
  const PetView({super.key, required this.game, this.cheer = 0, this.height = 260});
  final Game game;
  final int cheer;
  final double height;

  @override
  State<PetView> createState() => _PetViewState();
}

class _PetViewState extends State<PetView> with TickerProviderStateMixin {
  late final AnimationController _idle =
      AnimationController(vsync: this, duration: const Duration(seconds: 4))..repeat();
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
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: AnimatedBuilder(
          animation: Listenable.merge([_idle, _jump]),
          builder: (_, __) => CustomPaint(
            size: Size(double.infinity, widget.height),
            painter: _PetPainter(widget.game, _idle.value, _jump.value),
          ),
        ),
      );
}

class _PetPainter extends CustomPainter {
  _PetPainter(this.game, this.time, this.jump);
  final Game game;
  final double time, jump;

  static const dark = Color(0xFF282C3A);
  static const gold = Color(0xFFF0B432);

  @override
  void paint(Canvas canvas, Size size) {
    _background(canvas, size);

    final line = game.line, stage = game.stage, eq = game.equipped;
    final body = lineColors[line]!;
    final shade = Color.lerp(body, Colors.black, 0.3)!;
    final scale = min(size.width / 260, size.height / 240) * (0.85 + 0.08 * stage);
    final hop = sin(jump * pi * 3).abs() * 28;
    final breathe = sin(time * 2 * pi * 2) * 3;
    final ground = size.height * 0.88;

    void oval(Color c, double x, double y, double w, double h) => canvas.drawOval(
        Rect.fromCenter(center: Offset(x, y), width: w, height: h), Paint()..color = c);
    void shape(Color c, List<double> p) {
      final path = Path()..moveTo(p[0], p[1]);
      for (var i = 2; i < p.length; i += 2) {
        path.lineTo(p[i], p[i + 1]);
      }
      canvas.drawPath(path..close(), Paint()..color = c);
    }

    void stroke(Color c, double width, Offset a, Offset b) => canvas.drawLine(
        a,
        b,
        Paint()
          ..color = c
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round);

    canvas.save();
    canvas.translate(size.width / 2, ground - 78 * scale);
    canvas.scale(scale);
    oval(const Color(0x40000000), 0, 78, 120, 14);
    canvas.translate(0, -hop);

    if (line == 'run') shape(gold, [40, -20, 100, -45, 72, -10, 105, -5, 42, 25]);
    if (line == 'bike') {
      for (var i = 0; i < 3; i++) {
        stroke(Colors.white, 5, Offset(-105, -10.0 + i * 22), Offset(-72, -10.0 + i * 22));
      }
    }
    if (line == 'sport' && stage == 2) {
      shape(const Color(0xFFE2647D), [-45, 5, 45, 5, 80, 70, -80, 70]);
    }
    final earTop = stage == 2 ? -120.0 : -102.0;
    for (final side in [-1.0, 1.0]) {
      shape(shade, [side * 55, -25, side * 60, earTop, side * 15, -55]);
      if (line == 'walk') oval(const Color(0xFF509646), side * 62, earTop, 28, 18);
    }
    final shoes = eq['feet'] == 'shoes';
    for (final side in [-1.0, 1.0]) {
      oval(shoes ? const Color(0xFFDC4646) : shade, side * 32, 68, 42, 24);
      if (shoes) stroke(Colors.white, 3, Offset(side * 32 - 10, 66), Offset(side * 32 + 10, 66));
    }
    oval(body, 0, 5, 135 + breathe, 130 - breathe);
    oval(Color.lerp(body, Colors.white, 0.35)!, 0, 32, 75, 60);

    final closed = time < 0.04 || (game.rested && jump == 0);
    for (final side in [-1.0, 1.0]) {
      if (closed) {
        stroke(dark, 3, Offset(side * 25 - 9, -15), Offset(side * 25 + 9, -15));
      } else {
        oval(dark, side * 25, -15, 17, 22);
        oval(Colors.white, side * 25 + 3, -20, 6, 6);
      }
      oval(const Color(0xFFF596A0), side * 46, 4, 18, 10);
    }
    // boca: nunca triste, no máximo neutra
    if (game.happiness >= 60) {
      canvas.drawArc(
          Rect.fromCenter(center: const Offset(0, 2), width: 30, height: 22),
          0,
          pi,
          false,
          Paint()
            ..color = dark
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3);
    } else {
      stroke(dark, 3, const Offset(-9, 9), const Offset(9, 9));
    }

    if (eq['neck'] == 'scarf') {
      const red = Color(0xFFC83C50);
      stroke(red, 13, const Offset(-52, 28), const Offset(52, 28));
      stroke(red, 13, const Offset(30, 28), const Offset(42, 60));
    }
    if (eq['face'] == 'glasses') {
      for (final side in [-1.0, 1.0]) {
        oval(const Color(0xFF19191E), side * 25, -15, 34, 24);
      }
      stroke(const Color(0xFF19191E), 4, const Offset(-10, -17), const Offset(10, -17));
    }
    final head = eq['head'];
    if (head == 'cap' || head == 'eindhoven') {
      final c = head == 'cap' ? const Color(0xFF325ABE) : const Color(0xFFD22832);
      oval(c, 0, -62, 70, 36);
      stroke(c, 9, const Offset(0, -52), const Offset(56, -50));
      if (head == 'eindhoven') {
        final label = TextPainter(
          text: const TextSpan(
              text: '040', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold)),
          textDirection: TextDirection.ltr,
        )..layout();
        label.paint(canvas, Offset(-label.width / 2, -73));
      }
    } else if (head == 'party') {
      shape(const Color(0xFFE2647D), [-26, -55, 26, -55, 0, -112]);
      oval(gold, 0, -112, 16, 16);
    } else if (head == 'crown') {
      shape(gold, [-32, -55, -36, -92, -16, -74, 0, -98, 16, -74, 36, -92, 32, -55]);
    }
    canvas.restore();
  }

  void _background(Canvas canvas, Size size) {
    final kind = game.equipped['background'];
    final sky = kind == 'night'
        ? const Color(0xFF2D3460)
        : kind == 'beach'
            ? const Color(0xFF96D7F5)
            : const Color(0xFFB8E1FA);
    final soil = kind == 'night'
        ? const Color(0xFF3C5A50)
        : kind == 'beach'
            ? const Color(0xFFF0D696)
            : const Color(0xFF96CC78);
    canvas.drawRect(Offset.zero & size, Paint()..color = sky);
    final horizon = size.height * 0.75;
    if (kind == 'beach') {
      canvas.drawRect(Rect.fromLTWH(0, horizon - 18, size.width, 18), Paint()..color = const Color(0xFF46A0D7));
    }
    canvas.drawRect(Rect.fromLTWH(0, horizon, size.width, size.height - horizon), Paint()..color = soil);
    if (kind == 'night') {
      final star = Paint()..color = const Color(0xFFFFFAD2);
      for (var i = 0; i < 18; i++) {
        canvas.drawCircle(
            Offset(15.0 + (i * 97) % (size.width - 30), 12.0 + (i * 53) % (size.height / 2)), 2, star);
      }
    } else {
      canvas.drawCircle(Offset(size.width - 40, 40), 22, Paint()..color = const Color(0xFFFFDD5A));
    }
  }

  // O estado do jogo muda no mesmo objeto, por isso redesenha sempre.
  @override
  bool shouldRepaint(_PetPainter old) => true;
}
