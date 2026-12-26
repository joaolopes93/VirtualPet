import 'dart:math';

import 'package:flutter/material.dart';

import 'database.dart';
import 'db_factory_io.dart' if (dart.library.js_interop) 'db_factory_web.dart';
import 'game.dart';
import 'pet_view.dart';
import 'track_screen.dart';
import 'trainer_stub.dart' if (dart.library.js_interop) 'trainer_web.dart';

void main() => runApp(const PetApp());

class PetApp extends StatelessWidget {
  const PetApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'DigiPet',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          brightness: Brightness.dark,
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2BD4FF), brightness: Brightness.dark)
              .copyWith(primary: const Color(0xFF2BD4FF), onPrimary: const Color(0xFF06122E)),
          scaffoldBackgroundColor: const Color(0xFF0B1026),
        ),
        home: const Home(),
      );
}

class Home extends StatefulWidget {
  const Home({super.key});

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  PetDatabase? _db;
  Game? _game;
  String? _error;
  int _tab = 0;
  int _cheer = 0;
  final _name = TextEditingController();

  Game get game => _game!;

  @override
  void initState() {
    super.initState();
    _open();
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    try {
      final db = await PetDatabase.open(platformFactory, await databasePath());
      final loaded = await db.load();
      if (!mounted) return;
      setState(() {
        _db = db;
        _game = loaded;
      });
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  /// Runs an action, updates the screen and saves to the database.
  Future<void> _act(void Function() action) async {
    final before = game.messages.isEmpty ? null : game.messages.first;
    setState(action);
    final messenger = ScaffoldMessenger.of(context);
    if (game.messages.isNotEmpty && game.messages.first != before) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(game.messages.first), duration: const Duration(seconds: 2)));
    }
    try {
      await _db!.save(game);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Could not save: $e')));
    }
  }

  Future<void> _gps() async {
    final km = await Navigator.push<Map<String, double>>(
        context, MaterialPageRoute(builder: (_) => const TrackScreen()));
    if (km == null || !mounted) return;
    final moved = km.entries.where((e) => e.value >= 0.05).toList();
    if (moved.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Too little movement to count.')));
      return;
    }
    await _act(() {
      for (final e in moved) {
        final rounded = (e.value * 100).round() / 100;
        if (game.register(e.key, rounded) > 0) _cheer++;
      }
    });
  }

  Future<void> _train(String exercise) async {
    if (!cameraSupported) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Camera training works in the web version for now.')));
      return;
    }
    try {
      final reps = await countReps(exercise);
      if (reps <= 0 || !mounted) return;
      await _act(() {
        if (game.register(exercise, reps.toDouble()) > 0) _cheer++;
      });
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Camera error: $e')));
    }
  }

  Future<void> _manual() async {
    var type = 'walk';
    var amount = activities[type]!.initial;
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(builder: (context, update) {
        final a = activities[type]!;
        void change(int direction) =>
            update(() => amount = min(a.dailyMax, max(a.step, amount + direction * a.step)));
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Wrap(spacing: 8, children: [
                for (final e in activities.entries)
                  ChoiceChip(
                    label: Text(e.value.name),
                    selected: type == e.key,
                    onSelected: (_) => update(() {
                      type = e.key;
                      amount = e.value.initial;
                    }),
                  ),
              ]),
              const SizedBox(height: 12),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                IconButton.filledTonal(onPressed: () => change(-1), icon: const Icon(Icons.remove)),
                SizedBox(
                  width: 160,
                  child: Text('${formatAmount(amount)} ${a.unit}',
                      textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineMedium),
                ),
                IconButton.filledTonal(onPressed: () => change(1), icon: const Icon(Icons.add)),
              ]),
              const SizedBox(height: 12),
              FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Log it')),
            ]),
          ),
        );
      }),
    );
    if (ok != true || !mounted) return;
    await _act(() {
      if (game.register(type, amount) > 0) _cheer++;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return Scaffold(
        body: Center(
          child: Padding(padding: const EdgeInsets.all(24), child: Text('Database error:\n$_error')),
        ),
      );
    }
    if (_game == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (game.name.isEmpty) return _welcome();

    final pages = [_petPage, _challengePage, _shopPage, _badgePage];
    return Scaffold(
      appBar: AppBar(
        title: Text('${game.name}  ·  Lv ${game.level}'),
        actions: [
          Center(child: Text('${game.coins} coins', style: const TextStyle(fontWeight: FontWeight.bold))),
          IconButton(tooltip: 'Restart', icon: const Icon(Icons.restart_alt), onPressed: _confirmReset),
        ],
      ),
      // limited width so it does not stretch on tablets or desktop
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: ListView(
            key: ValueKey(_tab),
            padding: const EdgeInsets.all(12),
            children: pages[_tab](),
          ),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.pets), label: 'Partner'),
          NavigationDestination(icon: Icon(Icons.groups), label: 'Quests'),
          NavigationDestination(icon: Icon(Icons.storefront), label: 'Shop'),
          NavigationDestination(icon: Icon(Icons.emoji_events), label: 'Records'),
        ],
      ),
    );
  }

  Widget _welcome() {
    void start() {
      final name = _name.text.trim();
      if (name.isEmpty) return;
      _act(() {
        game.name = name;
        game.notify('Hi! I am $name. Shall we get moving?');
      });
    }

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(children: [
              PetView(game: game),
              const SizedBox(height: 24),
              TextField(
                controller: _name,
                maxLength: 14,
                textAlign: TextAlign.center,
                decoration: const InputDecoration(labelText: 'Name your partner', border: OutlineInputBorder()),
                onSubmitted: (_) => start(),
              ),
              FilledButton(onPressed: start, child: const Text('Start')),
            ]),
          ),
        ),
      ),
    );
  }

  Future<void> _confirmReset() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Start over?'),
        content: const Text('This deletes your partner and all progress.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );
    if (yes != true) return;
    await _db!.reset();
    final fresh = await _db!.load();
    if (!mounted) return;
    setState(() {
      _game = fresh;
      _tab = 0;
      _name.clear();
    });
  }

  Widget _card(List<Widget> children) => Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFF141C40),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFF2A4A8A), width: 1.5),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      );

  Widget _title(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text, style: Theme.of(context).textTheme.titleMedium),
      );

  Widget _bar(double fraction, [Color? color]) => LinearProgressIndicator(
        value: fraction.clamp(0.0, 1.0),
        minHeight: 10,
        color: color,
        borderRadius: BorderRadius.circular(5),
      );

  Widget _stat(String label, int value, Color color) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          SizedBox(width: 90, child: Text(label)),
          Expanded(child: _bar(value / 100, color)),
          SizedBox(width: 36, child: Text('$value', textAlign: TextAlign.end)),
        ]),
      );

  Widget _action(IconData icon, String label, Color color, VoidCallback onTap) => Expanded(
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: color,
              foregroundColor: const Color(0xFF06122E),
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
            onPressed: onTap,
            child: Column(children: [
              Icon(icon, size: 30),
              const SizedBox(height: 4),
              Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
            ]),
          ),
        ),
      );

  List<Widget> _petPage() {
    final need = xpToLevelUp(game.level);
    return [
      PetView(game: game, cheer: _cheer),
      const SizedBox(height: 8),
      _card([
        Text('${game.form}  ·  Day ${game.day}  ·  Streak ${game.streak}',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        const SizedBox(height: 8),
        _bar(game.xp / need),
        Text('${game.xp} / $need XP'),
        const SizedBox(height: 8),
        _stat('Energy', game.energy, const Color(0xFFFFC93C)),
        _stat('Mood', game.happiness, const Color(0xFFFF5D8F)),
        _stat('Health', game.health, const Color(0xFF39F0B0)),
      ]),
      Row(children: [
        _action(Icons.explore, 'GPS move', const Color(0xFF39F0B0), _gps),
        _action(Icons.fitness_center, 'Push-ups', const Color(0xFF2BD4FF), () => _train('pushup')),
        _action(Icons.accessibility_new, 'Squats', const Color(0xFFFFA62B), () => _train('squat')),
      ]),
      Row(children: [
        Expanded(child: TextButton(onPressed: _manual, child: const Text('Log manually'))),
        Expanded(child: TextButton(onPressed: () => _act(game.rest), child: const Text('Rest'))),
        Expanded(child: TextButton(onPressed: () => _act(game.endDay), child: const Text('Next day'))),
      ]),
      _card([
        _title('Daily mission${game.missionDone ? ' (done!)' : ''}'),
        Text(game.mission.text),
        const SizedBox(height: 8),
        _bar(game.missionProgress / game.mission.goal),
      ]),
      if (game.messages.isNotEmpty)
        _card([_title('Log'), for (final m in game.messages.take(6)) Text(m)]),
    ];
  }

  List<Widget> _challengePage() {
    final ranking = [MapEntry('${game.name} (you)', game.weekKm), ...game.friends.entries]
      ..sort((a, b) => b.value.compareTo(a.value));
    return [
      for (final e in challengeInfo.entries) _challengeCard(e.key, e.value),
      const Padding(
        padding: EdgeInsets.all(8),
        child: Text('On foot counts 1:1. 1 km also equals 3 km by bike, 15 min of sport, 50 push-ups or 60 squats.'),
      ),
      _card([
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Friends ranking (optional)'),
          value: game.showRanking,
          onChanged: (v) => _act(() => game.showRanking = v),
        ),
        if (game.showRanking)
          for (var i = 0; i < ranking.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                Expanded(child: Text('${i + 1}.  ${ranking[i].key}')),
                Text('${ranking[i].value.toStringAsFixed(1)} km'),
              ]),
            ),
      ]),
    ];
  }

  Widget _challengeCard(String key, ChallengeInfo info) {
    final c = game.challenges[key]!;
    return _card([
      _title(info.name),
      Text('${info.place}  ·  ${info.people} players  ·  ${c.daysLeft} days left'),
      const SizedBox(height: 8),
      _bar(c.progress / info.target),
      Text('${min(c.progress, info.target).toStringAsFixed(0)} / ${info.target.toStringAsFixed(0)} km'
          '${c.done ? '  ·  Complete!' : ''}'),
      Text('Your share: ${c.mine.toStringAsFixed(2)} km'),
      Text('Reward: ${info.xp} XP and ${info.coins} coins'),
      if (!c.joined) FilledButton(onPressed: () => _act(() => game.join(key)), child: const Text('Join')),
    ]);
  }

  List<Widget> _shopPage() => [
        PetView(game: game, height: 240),
        const Padding(padding: EdgeInsets.all(8), child: Text('Cosmetics only: no item gives an advantage.')),
        for (final e in shop.entries) _shopTile(e.key, e.value),
      ];

  Widget _shopTile(String key, ShopItem item) {
    final owned = game.items.contains(key);
    final used = game.isEquipped(key);
    final locked = !owned && item.price == null;
    final label = owned
        ? (used ? (item.slot == 'background' ? 'In use' : 'Remove') : 'Wear')
        : (locked ? 'Locked' : 'Buy');
    return Card(
      child: ListTile(
        title: Text(item.name),
        subtitle: Text(owned ? (used ? 'Equipped' : 'Owned') : (item.howTo ?? '${item.price} coins')),
        trailing: FilledButton.tonal(onPressed: () => _act(() => game.useItem(key)), child: Text(label)),
      ),
    );
  }

  List<Widget> _badgePage() => [
        _card([
          _title('Badges ${game.badges.length} / ${badgeInfo.length}'),
          for (final e in badgeInfo.entries)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                game.badges.contains(e.key) ? Icons.emoji_events : Icons.lock_outline,
                color: game.badges.contains(e.key) ? const Color(0xFFF0B432) : Colors.grey,
              ),
              title: Text(e.value[0]),
              subtitle: Text(e.value[1]),
            ),
        ]),
        _card([
          _title('Totals'),
          for (final e in activities.entries)
            Text('${e.value.name}: ${formatAmount(game.total(e.key))} ${e.value.unit}'),
          const SizedBox(height: 8),
          const Text('Evolution at levels 5 and 10 depends on your top activity. Gym reps count as sport.'),
        ]),
        _card([
          _title('History'),
          if (game.log.isEmpty) const Text('No activities yet.'),
          for (final a in game.log.reversed.take(20))
            Text('Day ${a.day}: ${activities[a.type]!.name} '
                '${formatAmount(a.amount)} ${activities[a.type]!.unit} (+${a.xp} XP)'),
        ]),
      ];
}
