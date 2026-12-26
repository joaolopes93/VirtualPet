/// Regras do jogo, sem nada de interface nem de base de dados.
library;

import 'dart:math';

class Activity {
  const Activity(this.name, this.unit, this.xpPerUnit, this.kmPerUnit, this.dailyMax, this.step, this.initial);
  final String name, unit;
  final double xpPerUnit, kmPerUnit, dailyMax, step, initial;
}

const activities = <String, Activity>{
  'walk': Activity('Caminhar', 'km', 10, 1, 30, 0.5, 2),
  'run': Activity('Correr', 'km', 15, 1, 42, 0.5, 3),
  'bike': Activity('Bicicleta', 'km', 4, 1 / 3, 150, 1, 5),
  'sport': Activity('Desporto', 'min', 1.2, 1 / 15, 240, 5, 30),
};

const lines = <String, List<String>>{
  'walk': ['Explorador', 'Grande Explorador'],
  'run': ['Relâmpago', 'Super Relâmpago'],
  'bike': ['Ciclone', 'Furacão'],
  'sport': ['Campeão', 'Lenda'],
};

class ShopItem {
  const ShopItem(this.name, this.slot, this.price, [this.howTo]);
  final String name, slot;
  final int? price; // null = só se desbloqueia a jogar
  final String? howTo;
}

const shop = <String, ShopItem>{
  'cap': ShopItem('Boné', 'head', 40),
  'party': ShopItem('Chapéu de festa', 'head', 60),
  'crown': ShopItem('Coroa', 'head', null, 'Chegar ao nível 8'),
  'eindhoven': ShopItem('Boné Eindhoven', 'head', null, 'Desafio Eindhoven'),
  'glasses': ShopItem('Óculos de sol', 'face', 50),
  'scarf': ShopItem('Cachecol', 'neck', 45),
  'shoes': ShopItem('Sapatilhas', 'feet', 70),
  'park': ShopItem('Fundo: Parque', 'background', 0),
  'beach': ShopItem('Fundo: Praia', 'background', 120),
  'night': ShopItem('Fundo: Noite', 'background', 150),
};

const badgeInfo = <String, List<String>>{
  'first': ['Primeiro Desafio', 'Completa um desafio em que participaste'],
  'km10': ['Caminhante 10 km', 'Soma 10 km a caminhar'],
  'helper': ['Ajudante da Comunidade', 'Completa 3 desafios'],
  'km100': ['100 km no Total', 'Soma 100 km a pé ou de bicicleta'],
  'eindhoven': ['Eindhoven Explorer', 'Completa o desafio de Eindhoven'],
  'week': ['Semana em Movimento', 'Sequência de 7 dias'],
  'evolution': ['Nova Forma', 'Evolui o teu animal'],
};

class ChallengeInfo {
  const ChallengeInfo(this.name, this.place, this.target, this.start, this.people, this.days,
      this.xp, this.coins, this.minKm, this.maxKm);
  final String name, place;
  final double target, start, minKm, maxKm;
  final int people, days, xp, coins;
}

const challengeInfo = <String, ChallengeInfo>{
  'eindhoven': ChallengeInfo('Eindhoven Explorer', 'Eindhoven', 180, 137, 47, 7, 150, 100, 5, 11),
  'club': ChallengeInfo('Clube de Corrida', 'Universidade', 90, 20, 12, 10, 100, 70, 5, 10),
  'friends': ChallengeInfo('Passeio de Amigos', 'Privado', 30, 0, 4, 5, 60, 40, 2, 7),
};

class ChallengeState {
  ChallengeState(this.progress, this.daysLeft, this.joined);
  double progress;
  double mine = 0;
  int daysLeft;
  bool joined;
  bool done = false;
}

class LogEntry {
  LogEntry(this.id, this.day, this.type, this.amount, this.xp);
  final int id, day, xp;
  final String type;
  final double amount;
}

class Mission {
  const Mission(this.text, this.types, this.goal);
  final String text;
  final List<String> types;
  final double goal;
}

const missions = [
  Mission('Caminha 2 km', ['walk'], 2),
  Mission('Faz 20 min de desporto', ['sport'], 20),
  Mission('Pedala 5 km', ['bike'], 5),
  Mission('Corre ou caminha 3 km', ['walk', 'run'], 3),
];

const neighbours = ['João', 'Ana', 'Mark', 'Sofia', 'Daan', 'Lotte', 'Rui', 'Emma'];

int xpToLevelUp(int level) => 50 + 30 * (level - 1);

String formatAmount(double v) => v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1);

int _limit(int v, [int low = 0]) => min(100, max(low, v));

class Game {
  Game({Random? random}) : _random = random ?? Random();

  final Random _random;

  static const dailyFullXp = 150; // acima disto o XP vale 25%
  static const activeDayXp = 10;

  String name = '';
  int level = 1, xp = 0, coins = 30, day = 1;
  int energy = 80, happiness = 70, health = 80;
  int streak = 0, misses = 0, stage = 0, xpToday = 0, completed = 0;
  String? line;
  bool rested = false, activeToday = false, missionDone = false, showRanking = false;
  double weekKm = 0;

  final List<LogEntry> log = [];
  final List<String> messages = [];
  final Set<String> items = {'park'};
  final Set<String> badges = {};
  final Map<String, String> equipped = {'background': 'park'};
  final Map<String, double> friends = {'Ana': 4.2, 'João': 3.0, 'Mark': 6.5};
  final Map<String, ChallengeState> challenges = {
    for (final e in challengeInfo.entries)
      e.key: ChallengeState(e.value.start, e.value.days, e.key == 'eindhoven'),
  };

  // ---------------------------------------------------------- consultas
  double total(String type) =>
      log.where((a) => a.type == type).fold(0.0, (s, a) => s + a.amount);

  double doneToday(String type) => log
      .where((a) => a.type == type && a.day == day)
      .fold(0.0, (s, a) => s + a.amount);

  int xpFrom(String type) => log.where((a) => a.type == type).fold(0, (s, a) => s + a.xp);

  String get form => stage == 0 ? 'Cria' : lines[line]![stage - 1];

  Mission get mission => missions[(day - 1) % missions.length];

  double get missionProgress =>
      min(mission.goal, mission.types.fold(0.0, (s, t) => s + doneToday(t)));

  bool isEquipped(String item) => equipped[shop[item]!.slot] == item;

  // ---------------------------------------------------------- progresso
  void notify(String text) {
    messages.insert(0, text);
    if (messages.length > 30) messages.removeLast();
  }

  void gainXp(int amount) {
    xp += amount;
    while (xp >= xpToLevelUp(level)) {
      xp -= xpToLevelUp(level);
      level++;
      coins += 20;
      notify('Subiste para o nível $level! +20 moedas');
    }
    if (level >= 8) _giveItem('crown');
    _evolve();
  }

  void _evolve() {
    final next = level >= 10 ? 2 : (level >= 5 ? 1 : 0);
    if (next <= stage) return;
    // a forma depende da atividade que mais XP deu
    line ??= activities.keys.reduce((a, b) => xpFrom(b) > xpFrom(a) ? b : a);
    stage = next;
    notify('$name evoluiu para $form!');
    _giveBadge('evolution');
  }

  void _giveItem(String key) {
    if (items.add(key)) notify('Novo item: ${shop[key]!.name}');
  }

  void _giveBadge(String key) {
    if (badges.add(key)) notify('Medalha: ${badgeInfo[key]![0]}');
  }

  // ---------------------------------------------------------- ações
  /// Regista uma atividade e devolve o XP ganho (0 se não foi aceite).
  int register(String type, double amount) {
    final a = activities[type]!;
    amount = min(amount, a.dailyMax - doneToday(type));
    if (amount <= 0) {
      notify('Limite diário de ${a.name.toLowerCase()} atingido. Descansa!');
      return 0;
    }
    final raw = a.xpPerUnit * amount;
    final full = min(raw, max(0, dailyFullXp - xpToday).toDouble());
    final gained = (full + (raw - full) * 0.25).round();

    log.add(LogEntry(log.length + 1, day, type, amount, gained));
    xpToday += gained;
    coins += gained ~/ 5;
    happiness = _limit(happiness + 4 + gained ~/ 12);
    health = _limit(health + 2 + gained ~/ 25);
    energy = _limit(energy - gained ~/ 8, 20);
    notify('${a.name}: ${formatAmount(amount)} ${a.unit}  (+$gained XP)');

    if (!activeToday && xpToday >= activeDayXp) {
      activeToday = true;
      misses = 0;
      streak++;
      final bonus = min(5 * (streak - 1), 25);
      if (bonus > 0) {
        notify('Sequência de $streak dias: +$bonus XP');
        gainXp(bonus);
      }
      if (streak >= 7) _giveBadge('week');
    }

    gainXp(gained);
    final km = amount * a.kmPerUnit;
    weekKm += km;
    _contribute(km);
    _checkMission();
    if (total('walk') >= 10) _giveBadge('km10');
    if (total('walk') + total('run') + total('bike') >= 100) _giveBadge('km100');
    return gained;
  }

  bool rest() {
    if (rested) {
      notify('Já descansou hoje.');
      return false;
    }
    rested = true;
    energy = _limit(energy + 35);
    health = _limit(health + 5);
    notify('Descanso: recuperar também faz parte do treino.');
    return true;
  }

  void _checkMission() {
    if (!missionDone && missionProgress >= mission.goal) {
      missionDone = true;
      coins += 20;
      notify('Missão do dia cumprida: +20 moedas, +20 XP');
      gainXp(20);
    }
  }

  void join(String key) {
    final c = challenges[key]!;
    if (c.joined) return;
    c.joined = true;
    notify('Entraste no desafio ${challengeInfo[key]!.name}.');
  }

  void _contribute(double km) {
    for (final e in challenges.entries) {
      final c = e.value;
      if (c.joined && !c.done) {
        c.mine += km;
        c.progress += km;
        _checkChallenge(e.key);
      }
    }
  }

  void _checkChallenge(String key) {
    final c = challenges[key]!, info = challengeInfo[key]!;
    if (c.done || c.progress < info.target - 1e-9) return;
    c.done = true;
    if (c.mine <= 0) {
      if (c.joined) notify('A comunidade completou ${info.name}.');
      return;
    }
    notify('Desafio ${info.name} completo! +${info.xp} XP, +${info.coins} moedas');
    coins += info.coins;
    completed++;
    _giveBadge('first');
    if (completed >= 3) _giveBadge('helper');
    if (key == 'eindhoven') {
      _giveBadge('eindhoven');
      _giveItem('eindhoven');
    }
    gainXp(info.xp);
  }

  void endDay() {
    // sem castigos: um dia falhado é perdoado e o descanso protege a sequência
    if (!activeToday && !rested) {
      misses++;
      if (misses >= 2) streak = 0;
    }
    energy = _limit(energy + 20);
    happiness = max(min(50, happiness), happiness - 4);

    for (final e in challenges.entries) {
      final c = e.value, info = challengeInfo[e.key]!;
      if (!c.done) {
        final km = (info.minKm + _random.nextDouble() * (info.maxKm - info.minKm)).roundToDouble();
        c.progress += km;
        if (c.joined) {
          final who = neighbours[_random.nextInt(neighbours.length)];
          notify('${info.name}: $who e outros somaram ${formatAmount(km)} km');
        }
        _checkChallenge(e.key);
      }
      c.daysLeft--;
      if (c.done || c.daysLeft <= 0) {
        if (!c.done && c.joined) notify('${info.name} terminou. Há uma nova ronda!');
        c
          ..progress = 0
          ..mine = 0
          ..daysLeft = info.days
          ..done = false;
      }
    }
    for (final friend in friends.keys.toList()) {
      friends[friend] = friends[friend]! + _random.nextInt(5);
    }
    day++;
    if ((day - 1) % 7 == 0) {
      weekKm = 0;
      friends.updateAll((_, __) => 0);
    }
    xpToday = 0;
    rested = false;
    activeToday = false;
    missionDone = false;
  }

  /// Compra (se preciso) e equipa ou retira um item. Só cosmético.
  bool useItem(String key) {
    final item = shop[key]!;
    if (!items.contains(key)) {
      final price = item.price;
      if (price == null) {
        notify('Desbloqueia com: ${item.howTo}');
        return false;
      }
      if (coins < price) {
        notify('Faltam ${price - coins} moedas.');
        return false;
      }
      coins -= price;
      items.add(key);
      equipped[item.slot] = key;
    } else if (isEquipped(key)) {
      if (item.slot != 'background') equipped.remove(item.slot);
    } else {
      equipped[item.slot] = key;
    }
    return true;
  }
}
