import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'database.dart';
import 'db_factory_io.dart' if (dart.library.js_interop) 'db_factory_web.dart';
import 'game.dart';
import 'pet_view.dart';
import 'steps_stub.dart' if (dart.library.js_interop) 'steps_web.dart';
import 'track_screen.dart';
import 'trainer_stub.dart' if (dart.library.js_interop) 'trainer_web.dart';

void main() => runApp(const PetApp());

class PetApp extends StatelessWidget {
  const PetApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'DigiPet',
        debugShowCheckedModeBanner: false,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.25)),
          child: child!,
        ),
        theme: ThemeData(
          fontFamily: 'VT323',
          brightness: Brightness.dark,
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2BD4FF), brightness: Brightness.dark)
              .copyWith(primary: const Color(0xFF2BD4FF), onPrimary: const Color(0xFF06122E)),
          scaffoldBackgroundColor: const Color(0xFF181425),
        ),
        home: const Home(),
      );
}

class Home extends StatefulWidget {
  const Home({super.key});

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with WidgetsBindingObserver {
  // live walking session
  Timer? _walkTimer;
  String _mode = 'idle';
  int _seen = 0, _pendingWalk = 0, _pendingRun = 0;
  bool _starting = false;
  bool _reveal = false;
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
    WidgetsBinding.instance.addObserver(this);
    _open();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _walkTimer?.cancel();
    _name.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // save the steps in case the app gets closed
    if (state != AppLifecycleState.resumed && _game != null) _flushSteps();
  }

  Future<void> _startWalking() async {
    if (_starting || _walkTimer != null) return;
    _starting = true;
    var ok = false;
    try {
      ok = await startSteps();
    } catch (_) {
      ok = false;
    }
    _starting = false;
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(stepsSupported
              ? 'No motion sensor, or permission denied.'
              : 'Step counting works in the web version for now.')));
      return;
    }
    _seen = 0;
    setState(() => _walkTimer = Timer.periodic(const Duration(milliseconds: 400), (_) => _pollSteps()));
    try {
      await WakelockPlus.enable();
    } catch (_) {
      // not every browser can keep the screen on
    }
  }

  void _pollSteps() {
    final total = sensorSteps();
    final rhythm = cadence();
    final fresh = total - _seen;
    _seen = total;
    setState(() {
      _mode = rhythm == 0 ? 'idle' : (rhythm >= 135 ? 'run' : 'walk');
      if (rhythm >= 135) {
        _pendingRun += fresh;
      } else {
        _pendingWalk += fresh;
      }
    });
    if (_pendingWalk + _pendingRun >= 250) _flushSteps();
  }

  Future<void> _flushSteps() async {
    final walk = _pendingWalk, run = _pendingRun;
    if (walk + run == 0) return;
    _pendingWalk = 0;
    _pendingRun = 0;
    await _act(() {
      if (walk > 0) game.register('walk', walk / stepsPerKm);
      if (run > 0) game.register('run', run / stepsPerKm);
    }, quiet: true);
  }

  Future<void> _stopWalking() async {
    if (_walkTimer == null) return;
    _walkTimer!.cancel();
    _pollSteps();
    stopSteps();
    setState(() {
      _walkTimer = null;
      _mode = 'idle';
    });
    WakelockPlus.disable().catchError((_) {});
    await _flushSteps();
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
  Future<void> _act(void Function() action, {bool quiet = false}) async {
    final before = game.messages.isEmpty ? null : game.messages.first;
    setState(action);
    final messenger = ScaffoldMessenger.of(context);
    if (!quiet && game.messages.isNotEmpty && game.messages.first != before) {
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
    await _stopWalking();
    if (!mounted) return;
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
    await _stopWalking();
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
    await _stopWalking();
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
          color: const Color(0xFF262B44),
          border: Border.all(color: const Color(0xFF8B9BB4), width: 4),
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
        borderRadius: BorderRadius.zero,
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
              shape: const RoundedRectangleBorder(),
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

  String get _speech {
    const idle = ['My legs are asleep. Wake them up!', 'The fridge is far. Walk there twice.', 'I counted all my pixels. Twice.'];
    const walking = ['Left, right, left... I am a genius.', 'Are we there yet? Where is there?', 'Look at us, being healthy!'];
    const running = ['WHY ARE WE RUNNING?!', 'My pixels are sweating!', 'Faster! The bugs are behind us!'];
    final lines = _mode == 'run' ? running : (_mode == 'walk' ? walking : idle);
    if (_mode == 'idle' && game.stepsToday >= stepGoal) return 'Goal smashed! I am so proud of us.';
    return lines[(DateTime.now().second ~/ 8) % lines.length];
  }

  List<Widget> _petPage() {
    final need = xpToLevelUp(game.level);
    final steps = game.stepsToday + _pendingWalk + _pendingRun;
    final walking = _walkTimer != null;
    return [
      PetView(game: game, mode: _mode, cheer: _cheer),
      _card([Text('"$_speech"', textAlign: TextAlign.center)]),
      _card([
        Text('$steps', textAlign: TextAlign.center, style: const TextStyle(fontSize: 64, color: Color(0xFFFEAE34))),
        Text('STEPS TODAY  /  $stepGoal', textAlign: TextAlign.center),
        const SizedBox(height: 8),
        _bar(steps / stepGoal, const Color(0xFF63C74D)),
        const SizedBox(height: 8),
        Text('Next chest in ${chestSteps - steps % chestSteps} steps', textAlign: TextAlign.center),
        Text('That is ${(steps * 1000 / stepsPerKm / 105).toStringAsFixed(1)} football pitches',
            textAlign: TextAlign.center),
        const SizedBox(height: 8),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: walking ? const Color(0xFFE43B44) : const Color(0xFF63C74D),
            foregroundColor: const Color(0xFF181425),
            shape: const RoundedRectangleBorder(),
            padding: const EdgeInsets.symmetric(vertical: 16),
          ),
          onPressed: walking ? _stopWalking : _startWalking,
          child: Text(walking ? 'STOP (${_mode.toUpperCase()})' : 'START WALKING', style: const TextStyle(fontSize: 26)),
        ),
        if (walking)
          const Text('Keep the app open. Phone in your hand or pocket, screen on.', textAlign: TextAlign.center),
      ]),
      Row(children: [
        _action(Icons.explore, 'GPS', const Color(0xFF63C74D), _gps),
        _action(Icons.fitness_center, 'Push-ups', const Color(0xFF2CE8F5), () => _train('pushup')),
        _action(Icons.accessibility_new, 'Squats', const Color(0xFFFEAE34), () => _train('squat')),
      ]),
      _card([
        Text('${game.form}  ·  Day ${game.day}  ·  Streak ${game.streak}'),
        _bar(game.xp / need),
        Text('${game.xp} / $need XP'),
        _stat('Energy', game.energy, const Color(0xFFFEE761)),
        _stat('Mood', game.happiness, const Color(0xFFF6757A)),
        _stat('Health', game.health, const Color(0xFF63C74D)),
      ]),
      _card([
        _title('Daily mission${game.missionDone ? ' (done!)' : ''}'),
        Text(game.mission.text),
        const SizedBox(height: 8),
        _bar(game.missionProgress / game.mission.goal),
      ]),
      Row(children: [
        Expanded(child: TextButton(onPressed: _manual, child: const Text('Log manually'))),
        Expanded(child: TextButton(onPressed: () => _act(game.rest), child: const Text('Rest'))),
        Expanded(
          child: TextButton(
            onPressed: () async {
              await _flushSteps();
              await _act(game.endDay);
            },
            child: const Text('Next day'),
          ),
        ),
      ]),
      if (game.messages.isNotEmpty)
        _card([_title('Log'), for (final m in game.messages.take(6)) Text(m)]),
    ];
  }

  Widget _dex() {
    Widget entry(String key, String name, String hint) {
      final current = key == spriteKey(game);
      Widget image = spriteFrame(key, 0, 72);
      if (!current && !_reveal) {
        image = ColorFiltered(colorFilter: const ColorFilter.mode(Color(0xFF000000), BlendMode.srcIn), child: image);
      }
      return ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Container(color: const Color(0xFF8B9BB4), child: image),
        title: Text(current || _reveal ? name : '???'),
        subtitle: Text(hint),
      );
    }

    return _card([
      _title('Evolution dex'),
      Text('Right now you are heading towards: ${lines[game.leaning]![0]}'),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Reveal all (demo)'),
        value: _reveal,
        onChanged: (v) => setState(() => _reveal = v),
      ),
      entry('baby', 'Byteling', 'Everyone starts here'),
      for (final e in lines.entries) ...[
        entry('${e.key}_1', e.value[0], 'Level 5 · ${lineHints[e.key]}'),
        entry('${e.key}_2', e.value[1], 'Level 10 · ${lineHints[e.key]}'),
      ],
    ]);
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
        _dex(),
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
          const Text('Gym reps count as sport.'),
        ]),
        _card([
          _title('History'),
          if (game.log.isEmpty) const Text('No activities yet.'),
          for (var d = game.day; d > 0 && d > game.day - 7; d--)
            if (game.log.any((a) => a.day == d))
              Text('Day $d: +${game.log.where((a) => a.day == d).fold<int>(0, (s, a) => s + a.xp)} XP'),
        ]),
      ];
}
