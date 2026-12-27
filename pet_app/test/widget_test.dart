import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:pet_app/database.dart';
import 'package:pet_app/game.dart';
import 'package:pet_app/tracker.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Game newGame() => Game(random: Random(1))..name = 'Pipoca';

void main() {
  test('document example: 137 + 10 = 147 km', () {
    final g = newGame();
    for (final km in [3.0, 2.5, 4.5]) {
      g.register('walk', km);
    }
    expect(g.challenges['eindhoven']!.progress, closeTo(147, 1e-6));
  });

  test('daily limit', () {
    final g = newGame()..register('walk', 500);
    expect(g.total('walk'), 30);
    expect(g.register('walk', 1), 0);
  });

  test('no harsh punishment', () {
    final g = newGame();
    for (var i = 0; i < 100; i++) {
      g.endDay();
    }
    expect(g.happiness, greaterThanOrEqualTo(50));
    expect(g.health, 80);
  });

  test('GPS counts walking and ignores vehicles', () {
    final t0 = DateTime(2026, 1, 1);
    final walk = GpsTracker();
    for (var i = 0; i <= 20; i++) {
      // about 11 m every 8 s = 5 km/h
      walk.add(51.44 + i * 0.0001, 5.47, 8, t0.add(Duration(seconds: i * 8)));
    }
    expect(walk.km['walk'], closeTo(0.222, 0.01));
    expect(walk.km['run'], 0);

    final car = GpsTracker();
    for (var i = 0; i <= 10; i++) {
      car.add(51.44 + i * 0.002, 5.47, 8, t0.add(Duration(seconds: i * 8)));
    }
    expect(car.total, 0);
  });

  test('gym reps lead to the sport evolution', () {
    final g = newGame();
    for (var i = 0; i < 6; i++) {
      g
        ..register('pushup', 80)
        ..register('squat', 80)
        ..endDay();
    }
    expect(g.line, 'sport');
  });

  test('mixing activities gives the jack of all trades', () {
    final g = newGame();
    for (var i = 0; i < 6; i++) {
      g
        ..register('walk', 3)
        ..register('run', 2)
        ..register('bike', 7)
        ..register('squat', 40)
        ..endDay();
    }
    expect(g.line, 'jack');
  });

  test('steps and treasure chests', () {
    final g = newGame()..register('walk', 1000 / stepsPerKm);
    expect(g.stepsToday, 1000);
    expect(g.messages.where((m) => m.startsWith('Treasure')).length, 2);
  });

  test('database round trip', () async {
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
