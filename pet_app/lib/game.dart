/// Regras do jogo, sem nada de interface nem de base de dados.
library;

import 'dart:math';

class Activity {
  const Activity(this.name, this.unit, this.xpPerUnit, this.kmPerUnit, this.dailyMax, this.step,
      this.initial, this.evolvesAs);
  final String name, unit, evolvesAs;
  final double xpPerUnit, kmPerUnit, dailyMax, step, initial;
}

const activities = <String, Activity>{
  'walk': Activity('Walk', 'km', 10, 1, 30, 0.5, 2, 'walk'),
  'run': Activity('Run', 'km', 15, 1, 42, 0.5, 3, 'run'),
  'bike': Activity('Bike', 'km', 4, 1 / 3, 150, 1, 5, 'bike'),
  'sport': Activity('Sport', 'min', 1.2, 1 / 15, 240, 5, 30, 'sport'),
  'pushup': Activity('Push-ups', 'reps', 1, 1 / 50, 200, 5, 10, 'sport'),
  'squat': Activity('Squats', 'reps', 0.8, 1 / 60, 300, 5, 15, 'sport'),
};

const lines = <String, List<String>>{
  'walk': ['Trailpup', 'Summit Sage'],
  'run': ['Dashling', 'Sprint Legend'],
  'bike': ['Pedalite', 'Tour Titan'],
  'sport': ['Buffling', 'Iron Colossus'],
  'jack': ['Jackling', 'Ace of All'],
};

const lineHints = <String, String>{
  'walk': 'Walk the most',
  'run': 'Run the most',
  'bike': 'Cycle the most',
  'sport': 'Train the most (gym, sport)',
  'jack': 'Mix it up: nothing above half',
};

const stepsPerKm = 1312;
const stepGoal = 6000;
const chestSteps = 500;

class ShopItem {
  const ShopItem(this.name, this.slot, this.price, [this.howTo]);
  final String name, slot;
  final int? price; // null = only unlocked by playing
  final String? howTo;
}

const shop = <String, ShopItem>{
  'cap': ShopItem('Cap', 'head', 40),
  'party': ShopItem('Party hat', 'head', 60),
  'crown': ShopItem('Crown', 'head', null, 'Reach level 8'),
  'eindhoven': ShopItem('Eindhoven cap', 'head', null, 'Eindhoven quest'),
  'glasses': ShopItem('Shades', 'face', 50),
  'scarf': ShopItem('Scarf', 'neck', 45),
  'shoes': ShopItem('Sneakers', 'feet', 70),
  'park': ShopItem('Zone: Data Park', 'background', 0),
  'beach': ShopItem('Zone: Net Beach', 'background', 120),
  'night': ShopItem('Zone: Night Grid', 'background', 150),
};

const badgeInfo = <String, List<String>>{
  'first': ['First Quest', 'Complete a quest you took part in'],
  'km10': ['10 km Walker', 'Walk 10 km in total'],
  'helper': ['Community Helper', 'Complete 3 quests'],
  'km100': ['100 km Total', 'Cover 100 km on foot or by bike'],
  'eindhoven': ['Eindhoven Explorer', 'Complete the Eindhoven quest'],
  'week': ['Week on the Move', 'Reach a 7-day streak'],
  'evolution': ['New Form', 'Evolve your partner'],
  'reps': ['Iron Body', 'Do 100 push-ups or squats'],
  'steps10k': ['10K Day', 'Take 10,000 steps in one day'],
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
  'club': ChallengeInfo('Running Club', 'University', 90, 20, 12, 10, 100, 70, 5, 10),
  'friends': ChallengeInfo('Friends Walk', 'Private', 30, 0, 4, 5, 60, 40, 2, 7),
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
  Mission('Walk 2 km', ['walk'], 2),
  Mission('Do 10 push-ups', ['pushup'], 10),
  Mission('Ride 5 km', ['bike'], 5),
  Mission('Do 15 squats', ['squat'], 15),
  Mission('Run or walk 3 km', ['walk', 'run'], 3),
];

const neighbours = ['João', 'Ana', 'Mark', 'Sofia', 'Daan', 'Lotte', 'Rui', 'Emma'];

int xpToLevelUp(int level) => 50 + 30 * (level - 1);

String formatAmount(double v) =>
    v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(2).replaceAll(RegExp(r'0$'), '');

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

  int xpFrom(String line) => log
      .where((a) => activities[a.type]!.evolvesAs == line)
      .fold(0, (s, a) => s + a.xp);

  String get form => stage == 0 ? 'Byteling' : lines[line]![stage - 1];

  /// Steps today, estimated from the distance on foot.
  int get stepsToday => ((doneToday('walk') + doneToday('run')) * stepsPerKm).round();

  /// The evolution line your activity is heading towards.
  String get leaning {
    var best = 'walk';
    var total = 0;
    for (final l in ['walk', 'run', 'bike', 'sport']) {
      total += xpFrom(l);
      if (xpFrom(l) > xpFrom(best)) best = l;
    }
    if (total == 0 || xpFrom(best) < total * 0.5) return 'jack';
    return best;
  }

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
      notify('Level up! Now level $level. +20 coins');
    }
    if (level >= 8) _giveItem('crown');
    _evolve();
  }

  void _evolve() {
    final next = level >= 10 ? 2 : (level >= 5 ? 1 : 0);
    if (next <= stage) return;
    // the form follows what you have been doing, and is checked again at each evolution
    line = leaning;
    stage = next;
    notify('$name evolved into $form!');
    _giveBadge('evolution');
  }

  void _giveItem(String key) {
    if (items.add(key)) notify('New item: ${shop[key]!.name}');
  }

  void _giveBadge(String key) {
    if (badges.add(key)) notify('Badge: ${badgeInfo[key]![0]}');
  }

  // ---------------------------------------------------------- ações
  /// Regista uma atividade e devolve o XP ganho (0 se não foi aceite).
  int register(String type, double amount) {
    final a = activities[type]!;
    amount = min(amount, a.dailyMax - doneToday(type));
    if (amount <= 0) {
      notify('Daily limit for ${a.name.toLowerCase()} reached. Time to rest!');
      return 0;
    }
    final raw = a.xpPerUnit * amount;
    final full = min(raw, max(0, dailyFullXp - xpToday).toDouble());
    final gained = (full + (raw - full) * 0.25).round();

    final stepsBefore = stepsToday;
    log.add(LogEntry(log.length + 1, day, type, amount, gained));
    coins += (xpToday + gained) ~/ 5 - xpToday ~/ 5;
    xpToday += gained;
    // a treasure chest every few hundred steps
    for (var i = stepsBefore ~/ chestSteps; i < stepsToday ~/ chestSteps; i++) {
      final loot = 5 + _random.nextInt(16);
      coins += loot;
      notify('Treasure chest! +$loot coins');
    }
    if (stepsToday >= 10000) _giveBadge('steps10k');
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
        notify('$streak-day streak: +$bonus XP');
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
    if (total('pushup') + total('squat') >= 100) _giveBadge('reps');
    if (total('walk') + total('run') + total('bike') >= 100) _giveBadge('km100');
    return gained;
  }

  bool rest() {
    if (rested) {
      notify('Already rested today.');
      return false;
    }
    rested = true;
    energy = _limit(energy + 35);
    health = _limit(health + 5);
    notify('Rest: recovery is part of training.');
    return true;
  }

  void _checkMission() {
    if (!missionDone && missionProgress >= mission.goal) {
      missionDone = true;
      coins += 20;
      notify('Daily mission done: +20 coins, +20 XP');
      gainXp(20);
    }
  }

  void join(String key) {
    final c = challenges[key]!;
    if (c.joined) return;
    c.joined = true;
    notify('You joined ${challengeInfo[key]!.name}.');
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
      if (c.joined) notify('The community completed ${info.name}.');
      return;
    }
    notify('${info.name} complete! +${info.xp} XP, +${info.coins} coins');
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
          notify('${info.name}: $who and others added ${formatAmount(km)} km');
        }
        _checkChallenge(e.key);
      }
      c.daysLeft--;
      if (c.done || c.daysLeft <= 0) {
        if (!c.done && c.joined) notify('${info.name} ended. A new round begins!');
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
        notify('Unlock it: ${item.howTo}');
        return false;
      }
      if (coins < price) {
        notify('You need ${price - coins} more coins.');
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
