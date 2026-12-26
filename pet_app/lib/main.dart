import 'dart:math';

import 'package:flutter/material.dart';

import 'database.dart';
import 'db_factory_io.dart' if (dart.library.js_interop) 'db_factory_web.dart';
import 'game.dart';
import 'pet_view.dart';

void main() => runApp(const PetApp());

class PetApp extends StatelessWidget {
  const PetApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Virtual Pet',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(colorSchemeSeed: const Color(0xFF5C6BC0)),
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
  String _type = 'walk';
  double _amount = 2;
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

  /// Faz uma ação, atualiza o ecrã e grava na base de dados.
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
      messenger.showSnackBar(SnackBar(content: Text('Não foi possível gravar: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return Scaffold(
        body: Center(
          child: Padding(padding: const EdgeInsets.all(24), child: Text('Erro na base de dados:\n$_error')),
        ),
      );
    }
    if (_game == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (game.name.isEmpty) return _welcome();

    final pages = [_petPage, _challengePage, _shopPage, _badgePage];
    return Scaffold(
      appBar: AppBar(
        title: Text('${game.name}  ·  Nv ${game.level}'),
        actions: [
          Center(child: Text('${game.coins} moedas', style: const TextStyle(fontWeight: FontWeight.bold))),
          IconButton(tooltip: 'Recomeçar', icon: const Icon(Icons.restart_alt), onPressed: _confirmReset),
        ],
      ),
      // largura limitada para não esticar em tablets ou no browser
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
          NavigationDestination(icon: Icon(Icons.pets), label: 'Animal'),
          NavigationDestination(icon: Icon(Icons.groups), label: 'Desafios'),
          NavigationDestination(icon: Icon(Icons.storefront), label: 'Loja'),
          NavigationDestination(icon: Icon(Icons.emoji_events), label: 'Conquistas'),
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
        game.notify('Olá! Eu sou $name. Vamos mexer-nos?');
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
                decoration: const InputDecoration(labelText: 'Nome do teu animal', border: OutlineInputBorder()),
                onSubmitted: (_) => start(),
              ),
              FilledButton(onPressed: start, child: const Text('Começar')),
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
        title: const Text('Recomeçar do zero?'),
        content: const Text('Apaga o animal e todo o progresso.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Apagar')),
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

  Widget _card(List<Widget> children) => Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
        ),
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

  void _changeAmount(int direction) {
    final a = activities[_type]!;
    setState(() => _amount = min(a.dailyMax, max(a.step, _amount + direction * a.step)));
  }

  List<Widget> _petPage() {
    final a = activities[_type]!;
    final need = xpToLevelUp(game.level);
    return [
      PetView(game: game, cheer: _cheer),
      _card([
        Text('${game.form}  ·  Dia ${game.day}  ·  Sequência ${game.streak}'),
        const SizedBox(height: 8),
        _bar(game.xp / need),
        Text('${game.xp} / $need XP'),
        const SizedBox(height: 8),
        _stat('Energia', game.energy, const Color(0xFFF0B432)),
        _stat('Felicidade', game.happiness, const Color(0xFFE2647D)),
        _stat('Saúde', game.health, const Color(0xFF43A06E)),
      ]),
      _card([
        _title('Registar atividade'),
        Wrap(spacing: 8, children: [
          for (final e in activities.entries)
            ChoiceChip(
              label: Text(e.value.name),
              selected: _type == e.key,
              onSelected: (_) => setState(() {
                _type = e.key;
                _amount = e.value.initial;
              }),
            ),
        ]),
        const SizedBox(height: 8),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          IconButton.filledTonal(onPressed: () => _changeAmount(-1), icon: const Icon(Icons.remove)),
          SizedBox(
            width: 140,
            child: Text('${formatAmount(_amount)} ${a.unit}',
                textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineMedium),
          ),
          IconButton.filledTonal(onPressed: () => _changeAmount(1), icon: const Icon(Icons.add)),
        ]),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: () => _act(() {
            if (game.register(_type, _amount) > 0) _cheer++;
          }),
          child: const Text('Registar'),
        ),
        Row(children: [
          Expanded(child: OutlinedButton(onPressed: () => _act(game.rest), child: const Text('Descansar'))),
          const SizedBox(width: 8),
          Expanded(child: OutlinedButton(onPressed: () => _act(game.endDay), child: const Text('Terminar o dia'))),
        ]),
      ]),
      _card([
        _title('Missão do dia${game.missionDone ? ' (cumprida!)' : ''}'),
        Text(game.mission.text),
        const SizedBox(height: 8),
        _bar(game.missionProgress / game.mission.goal),
      ]),
      if (game.messages.isNotEmpty)
        _card([_title('Diário'), for (final m in game.messages.take(6)) Text(m)]),
    ];
  }

  List<Widget> _challengePage() {
    final ranking = [MapEntry('${game.name} (tu)', game.weekKm), ...game.friends.entries]
      ..sort((a, b) => b.value.compareTo(a.value));
    return [
      for (final e in challengeInfo.entries) _challengeCard(e.key, e.value),
      const Padding(
        padding: EdgeInsets.all(8),
        child: Text('A pé conta 1:1. 3 km de bicicleta ou 15 min de desporto contam como 1 km.'),
      ),
      _card([
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Ranking de amigos (opcional)'),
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
      Text('${info.place}  ·  ${info.people} participantes  ·  faltam ${c.daysLeft} dias'),
      const SizedBox(height: 8),
      _bar(c.progress / info.target),
      Text('${min(c.progress, info.target).toStringAsFixed(0)} / ${info.target.toStringAsFixed(0)} km'
          '${c.done ? '  ·  Completo!' : ''}'),
      Text('O teu contributo: ${c.mine.toStringAsFixed(1)} km'),
      Text('Prémio: ${info.xp} XP e ${info.coins} moedas'),
      if (!c.joined) FilledButton(onPressed: () => _act(() => game.join(key)), child: const Text('Participar')),
    ]);
  }

  List<Widget> _shopPage() => [
        PetView(game: game, height: 220),
        const Padding(padding: EdgeInsets.all(8), child: Text('Só cosméticos: nenhum item dá vantagem.')),
        for (final e in shop.entries) _shopTile(e.key, e.value),
      ];

  Widget _shopTile(String key, ShopItem item) {
    final owned = game.items.contains(key);
    final used = game.isEquipped(key);
    final locked = !owned && item.price == null;
    final label = owned
        ? (used ? (item.slot == 'background' ? 'Em uso' : 'Tirar') : 'Usar')
        : (locked ? 'Bloqueado' : 'Comprar');
    return Card(
      child: ListTile(
        title: Text(item.name),
        subtitle: Text(owned ? (used ? 'Equipado' : 'Teu') : (item.howTo ?? '${item.price} moedas')),
        trailing: FilledButton.tonal(onPressed: () => _act(() => game.useItem(key)), child: Text(label)),
      ),
    );
  }

  List<Widget> _badgePage() => [
        _card([
          _title('Medalhas ${game.badges.length} / ${badgeInfo.length}'),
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
          _title('Totais'),
          for (final e in activities.entries)
            Text('${e.value.name}: ${formatAmount(game.total(e.key))} ${e.value.unit}'),
          const SizedBox(height: 8),
          const Text('Evolução no nível 5 e 10, conforme a atividade com mais XP.'),
        ]),
        _card([
          _title('Histórico'),
          if (game.log.isEmpty) const Text('Ainda sem atividades.'),
          for (final a in game.log.reversed.take(20))
            Text('Dia ${a.day}: ${activities[a.type]!.name} '
                '${formatAmount(a.amount)} ${activities[a.type]!.unit} (+${a.xp} XP)'),
        ]),
      ];
}
