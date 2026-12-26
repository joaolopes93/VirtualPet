import 'package:sqflite/sqflite.dart';

import 'game.dart';

/// Base de dados SQLite guardada no próprio telemóvel.
class PetDatabase {
  PetDatabase._(this._db);

  final Database _db;
  Future<void> _queue = Future.value();

  static Future<PetDatabase> open(DatabaseFactory factory, String path) async {
    final db = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, _) async {
          await db.execute('''
            CREATE TABLE pet (
              id INTEGER PRIMARY KEY CHECK (id = 1),
              name TEXT, level INTEGER, xp INTEGER, coins INTEGER, day INTEGER,
              energy INTEGER, happiness INTEGER, health INTEGER,
              streak INTEGER, misses INTEGER, line TEXT, stage INTEGER,
              xp_today INTEGER, rested INTEGER, active_today INTEGER,
              mission_done INTEGER, week_km REAL, show_ranking INTEGER,
              completed INTEGER)''');
          await db.execute('CREATE TABLE activities '
              '(id INTEGER PRIMARY KEY, day INTEGER, type TEXT, amount REAL, xp INTEGER)');
          await db.execute('CREATE TABLE challenges '
              '(key TEXT PRIMARY KEY, progress REAL, mine REAL, days_left INTEGER, '
              'joined INTEGER, done INTEGER)');
          await db.execute('CREATE TABLE items (key TEXT PRIMARY KEY, equipped INTEGER)');
          await db.execute('CREATE TABLE badges (key TEXT PRIMARY KEY)');
          await db.execute('CREATE TABLE messages (position INTEGER PRIMARY KEY, body TEXT)');
          await db.execute('CREATE TABLE friends (name TEXT PRIMARY KEY, km REAL)');
        },
      ),
    );
    return PetDatabase._(db);
  }

  /// As gravações são feitas uma de cada vez, pela ordem em que são pedidas.
  Future<void> save(Game g) {
    final result = _queue.then((_) => _write(g));
    _queue = result.catchError((_) {});
    return result;
  }

  Future<void> _write(Game g) => _db.transaction((tx) async {
        final batch = tx.batch();
        batch.insert(
          'pet',
          {
            'id': 1,
            'name': g.name,
            'level': g.level,
            'xp': g.xp,
            'coins': g.coins,
            'day': g.day,
            'energy': g.energy,
            'happiness': g.happiness,
            'health': g.health,
            'streak': g.streak,
            'misses': g.misses,
            'line': g.line,
            'stage': g.stage,
            'xp_today': g.xpToday,
            'rested': g.rested ? 1 : 0,
            'active_today': g.activeToday ? 1 : 0,
            'mission_done': g.missionDone ? 1 : 0,
            'week_km': g.weekKm,
            'show_ranking': g.showRanking ? 1 : 0,
            'completed': g.completed,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        for (final a in g.log) {
          batch.insert(
            'activities',
            {'id': a.id, 'day': a.day, 'type': a.type, 'amount': a.amount, 'xp': a.xp},
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
        for (final table in ['challenges', 'items', 'badges', 'messages', 'friends']) {
          batch.delete(table);
        }
        g.challenges.forEach((key, c) => batch.insert('challenges', {
              'key': key,
              'progress': c.progress,
              'mine': c.mine,
              'days_left': c.daysLeft,
              'joined': c.joined ? 1 : 0,
              'done': c.done ? 1 : 0,
            }));
        for (final key in g.items) {
          batch.insert('items', {'key': key, 'equipped': g.isEquipped(key) ? 1 : 0});
        }
        for (final key in g.badges) {
          batch.insert('badges', {'key': key});
        }
        for (var i = 0; i < g.messages.length; i++) {
          batch.insert('messages', {'position': i, 'body': g.messages[i]});
        }
        g.friends.forEach((name, km) => batch.insert('friends', {'name': name, 'km': km}));
        await batch.commit(noResult: true);
      });

  /// Devolve o jogo guardado, ou um jogo novo.
  Future<Game> load() async {
    final g = Game();
    final rows = await _db.query('pet');
    if (rows.isEmpty) return g;
    final r = rows.first;
    int n(String k) => (r[k] as num).toInt();
    g
      ..name = r['name'] as String
      ..level = n('level')
      ..xp = n('xp')
      ..coins = n('coins')
      ..day = n('day')
      ..energy = n('energy')
      ..happiness = n('happiness')
      ..health = n('health')
      ..streak = n('streak')
      ..misses = n('misses')
      ..line = (r['line'] as String?)
      ..stage = n('stage')
      ..xpToday = n('xp_today')
      ..rested = n('rested') == 1
      ..activeToday = n('active_today') == 1
      ..missionDone = n('mission_done') == 1
      ..weekKm = (r['week_km'] as num).toDouble()
      ..showRanking = n('show_ranking') == 1
      ..completed = n('completed');

    for (final a in await _db.query('activities', orderBy: 'id')) {
      g.log.add(LogEntry(
        (a['id'] as num).toInt(),
        (a['day'] as num).toInt(),
        a['type'] as String,
        (a['amount'] as num).toDouble(),
        (a['xp'] as num).toInt(),
      ));
    }
    for (final c in await _db.query('challenges')) {
      final state = g.challenges[c['key']];
      if (state == null) continue;
      state
        ..progress = (c['progress'] as num).toDouble()
        ..mine = (c['mine'] as num).toDouble()
        ..daysLeft = (c['days_left'] as num).toInt()
        ..joined = c['joined'] == 1
        ..done = c['done'] == 1;
    }
    g.items.clear();
    g.equipped.clear();
    for (final i in await _db.query('items')) {
      final key = i['key'] as String;
      g.items.add(key);
      if (i['equipped'] == 1) g.equipped[shop[key]!.slot] = key;
    }
    g.badges.addAll((await _db.query('badges')).map((b) => b['key'] as String));
    g.messages.addAll((await _db.query('messages', orderBy: 'position'))
        .map((m) => m['body'] as String));
    for (final f in await _db.query('friends')) {
      g.friends[f['name'] as String] = (f['km'] as num).toDouble();
    }
    return g;
  }

  Future<void> reset() async {
    await _queue;
    await _db.transaction((tx) async {
      for (final t in ['pet', 'activities', 'challenges', 'items', 'badges', 'messages', 'friends']) {
        await tx.delete(t);
      }
    });
  }

  Future<void> close() async {
    await _queue;
    await _db.close();
  }
}
