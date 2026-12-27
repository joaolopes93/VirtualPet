import 'dart:async';

import 'package:flutter/material.dart';

import 'game.dart';
import 'sprites.dart';

String spriteKey(Game game) => game.stage == 0 ? 'baby' : '${game.line}_${game.stage}';

Widget pixelImage(String name, {double? width, double? height}) => Image.asset(
      'assets/pixel/$name.png',
      width: width,
      height: height,
      fit: BoxFit.fill,
      filterQuality: FilterQuality.none,
      gaplessPlayback: true,
    );

/// One frame of a form's strip: 0-1 idle, 2-5 walk, 6-9 run.
Widget spriteFrame(String key, int frame, double size) => SizedBox(
      width: size,
      height: size,
      child: ClipRect(
        child: OverflowBox(
          alignment: Alignment.topLeft,
          minWidth: size * 10,
          maxWidth: size * 10,
          minHeight: size,
          maxHeight: size,
          child: Transform.translate(
            offset: Offset(-frame * size, 0),
            child: pixelImage(key, width: size * 10, height: size),
          ),
        ),
      ),
    );

/// The 8-bit partner. [mode] is 'idle', 'walk' or 'run'; changing [cheer] makes it jump.
class PetView extends StatefulWidget {
  const PetView({super.key, required this.game, this.mode = 'idle', this.cheer = 0, this.height = 260});
  final Game game;
  final String mode;
  final int cheer;
  final double height;

  @override
  State<PetView> createState() => _PetViewState();
}

class _PetViewState extends State<PetView> {
  late final Timer _timer;
  int _tick = 0;
  int _jump = 0; // ticks left of the happy jump
  double _scroll = 0;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 90), (_) {
      setState(() {
        _tick++;
        if (_jump > 0) _jump--;
        _scroll += widget.mode == 'run' ? 2.5 : (widget.mode == 'walk' ? 1 : 0);
      });
    });
  }

  @override
  void didUpdateWidget(PetView old) {
    super.didUpdateWidget(old);
    if (old.cheer != widget.cheer) _jump = 12;
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final game = widget.game;
    final key = spriteKey(game);
    final index = widget.mode == 'run'
        ? 6 + _tick % 4
        : widget.mode == 'walk'
            ? 2 + (_tick ~/ 2) % 4
            : (_tick ~/ 6) % 2;
    const frames = ['idle0', 'idle1', 'walk0', 'walk1', 'walk2', 'walk3', 'run0', 'run1', 'run2', 'run3'];
    final name = '${key}_${frames[index]}';
    final anchors = spriteAnchors[name]!;

    return Container(
      height: widget.height,
      decoration: BoxDecoration(border: Border.all(color: const Color(0xFFFEAE34), width: 6)),
      child: ClipRect(
        child: LayoutBuilder(builder: (context, box) {
          final s = box.maxHeight / 80; // one background pixel
          final tile = 128 * s;
          final left = (box.maxWidth - 48 * s) / 2;
          final hop = _jump > 0 ? (6 - (_jump - 6).abs()) * 2.0 : 0.0;
          final top = (26 - hop) * s;
          final zone = game.equipped['background'] ?? 'park';

          Widget item(String id, int anchor, {String? image}) {
            final size = itemSizes[id]!;
            return Positioned(
              left: left + (anchors[anchor] - size[2]) * s,
              top: top + (anchors[anchor + 1] - size[3]) * s,
              child: pixelImage(image ?? 'item_$id', width: size[0] * s, height: size[1] * s),
            );
          }

          final worn = game.equipped;
          return Stack(children: [
            for (var x = -(_scroll * s % tile); x < box.maxWidth; x += tile)
              Positioned(left: x, top: 0, child: pixelImage('bg_$zone', width: tile + 1, height: box.maxHeight)),
            Positioned(left: left, top: top, child: spriteFrame(key, index, 48 * s)),
            if (worn['feet'] == 'shoes') ...[item('shoe', 6), item('shoe', 8)],
            if (worn['neck'] != null) item(worn['neck']!, 4),
            if (worn['face'] != null) item(worn['face']!, 2),
            if (worn['head'] != null) item(worn['head']!, 0),
          ]);
        }),
      ),
    );
  }
}
