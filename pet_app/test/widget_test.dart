import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:pet_app/database.dart';
import 'package:pet_app/game.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Game newGame() => Game(random: Random(1))..name = 'Pipoca';

void main() {
  test('exemplo do documento: 137 + 10 = 147 km', () {
    final g = newGame();
    for (final km in [3.0, 2.5, 4.5]) {
      g.register('walk', km);
    }
    expect(g.challenges['eindhoven']!.progress, closeTo(147, 1e-6));
  });

  test('limite diário', () {
    final g = newGame()..register('walk', 500);
    expect(g.total('walk'), 30);
    expect(g.register('walk', 1), 0);
  });

  test('não há castigo severo', () {
    final g = newGame();
    for (var i = 0; i < 100; i++) {
      g.endDay();
    }
    expect(g.happiness, greaterThanOrEqualTo(50));
    expect(g.health, 80);
  });

  test('o que se grava na base de dados volta igual', () async {
    sqfliteFfiInit();
    final folder = await Directory.systemTemp.createTemp('pet');
    final path = '${folder.path}/pet.db';

    final db = await PetDatabase.open(databaseFactoryFfi, path);
    final g = newGame()
      ..register('run', 5)
      ..coins = 100
      ..useItem('cap')
      ..endDay();
    await db.save(g);
    await db.close();

    final again = await PetDatabase.open(databaseFactoryFfi, path);
    final loaded = await again.load();
    expect(loaded.name, 'Pipoca');
    expect(loaded.day, 2);
    expect(loaded.coins, g.coins);
    expect(loaded.total('run'), 5);
    expect(loaded.isEquipped('cap'), isTrue);
    expect(loaded.messages, g.messages);
    await again.reset();
    expect((await again.load()).name, '');
    await again.close();
    await folder.delete(recursive: true);
  });
}
