// Destan Kartları: Türk ve Orta Asya destanlarından esinli roguelike deste
// kurma. Saf Dart (Flutter'sız): arayüz ve bot aynı kuralları kullanır.
//
// Sefer: dallanan bir yol haritası (karşılaşma, güçlü düşman, ocak, ozan,
// hazine) ve sonunda destan bekçisi (Tepegöz, Şahmaran, Erlik). Her tur 3
// enerji ve 5 kart; düşmanın niyeti önceden görünür. Ödüller sabittir ve
// önceden görünür (rastgele paket yok).
import 'dart:math' as math;

import 'package:studio_core/core/rng.dart';

class DkCard {
  final String id;
  final int cost, dmg, hits, blk, draw, str, weak, poison, heal, energy, thorns;
  final bool pierce, exhaust, blkDmg;
  const DkCard(this.id, this.cost,
      {this.dmg = 0,
      this.hits = 1,
      this.blk = 0,
      this.draw = 0,
      this.str = 0,
      this.weak = 0,
      this.poison = 0,
      this.heal = 0,
      this.energy = 0,
      this.thorns = 0,
      this.pierce = false,
      this.exhaust = false,
      this.blkDmg = false});
  bool get attacks => dmg > 0 || blkDmg;
}

/// Kartlar. Kimliğin sonundaki '+' güçlendirilmiş (ocakta dövülmüş) karttır.
const Map<String, DkCard> kDkCards = {
  'kilic': DkCard('kilic', 1, dmg: 6),
  'kalkan': DkCard('kalkan', 1, blk: 5),
  // kahraman kartları
  'basat': DkCard('basat', 1, dmg: 7, pierce: true),
  'beyrek': DkCard('beyrek', 0, draw: 2),
  'bogac': DkCard('bogac', 2, dmg: 11, weak: 1),
  'dumrul': DkCard('dumrul', 1, blk: 7, thorns: 2),
  // ödül kartları
  'tulpar': DkCard('tulpar', 1, dmg: 6, draw: 1),
  'bozkurt': DkCard('bozkurt', 1, dmg: 4, hits: 2, weak: 1),
  'kopuz': DkCard('kopuz', 1, draw: 2, energy: 1, exhaust: true),
  'akkalkan': DkCard('akkalkan', 2, blk: 13),
  'ok': DkCard('ok', 1, dmg: 8, pierce: true),
  'yilanotu': DkCard('yilanotu', 1, poison: 5),
  'od': DkCard('od', 2, dmg: 3, hits: 4),
  'umay': DkCard('umay', 1, heal: 6, blk: 4, exhaust: true),
  'davul': DkCard('davul', 1, str: 2),
  'boran': DkCard('boran', 1, blk: 6, weak: 2),
  'demir': DkCard('demir', 1, blk: 5, thorns: 3),
  'kartal': DkCard('kartal', 2, dmg: 14),
  'kut': DkCard('kut', 0, energy: 2, exhaust: true),
  'simsek': DkCard('simsek', 3, dmg: 24),
  'yel': DkCard('yel', 1, draw: 3, exhaust: true),
  'karsi': DkCard('karsi', 1, blkDmg: true),
  'zehirok': DkCard('zehirok', 1, dmg: 4, poison: 3),
  'kamci': DkCard('kamci', 1, dmg: 5, blk: 5),
  // düşmanın soktuğu kart
  'karasis': DkCard('karasis', 1, exhaust: true),
};

const List<String> kDkPool = [
  'tulpar', 'bozkurt', 'kopuz', 'akkalkan', 'ok', 'yilanotu', 'od', 'umay', 'davul', //
  'boran', 'demir', 'kartal', 'kut', 'simsek', 'yel', 'karsi', 'zehirok', 'kamci',
];

/// Botun ödül sıralaması.
const Map<String, int> kDkRank = {
  'kartal': 9, 'od': 9, 'ok': 8, 'zehirok': 8, 'yilanotu': 8, 'akkalkan': 8, 'tulpar': 7, 'bozkurt': 7, //
  'boran': 7, 'kamci': 7, 'davul': 6, 'demir': 6, 'simsek': 6, 'kopuz': 6, 'yel': 5, 'kut': 5, 'umay': 5, 'karsi': 3,
  'basat': 7, 'beyrek': 6, 'bogac': 8, 'dumrul': 6, 'kilic': 2, 'kalkan': 1,
};

String dkBase(String id) => id.endsWith('+') ? id.substring(0, id.length - 1) : id;
bool dkUp(String id) => id.endsWith('+');

/// Kartın etkisi (güçlendirme dahil).
DkCard dkCard(String id) {
  final k = kDkCards[dkBase(id)]!;
  if (!dkUp(id)) return k;
  return DkCard(k.id, k.cost >= 3 ? k.cost - 1 : k.cost,
      dmg: k.dmg > 0 ? k.dmg + (k.hits > 1 ? 1 : 3) : 0,
      hits: k.hits,
      blk: k.blk > 0 ? k.blk + 3 : 0,
      draw: k.draw > 0 && k.dmg == 0 && k.blk == 0 ? k.draw + 1 : k.draw,
      str: k.str > 0 ? k.str + 1 : 0,
      weak: k.weak,
      poison: k.poison > 0 ? k.poison + 2 : 0,
      heal: k.heal > 0 ? k.heal + 3 : 0,
      energy: k.energy,
      thorns: k.thorns > 0 ? k.thorns + 2 : 0,
      pierce: k.pierce,
      exhaust: k.exhaust,
      blkDmg: k.blkDmg);
}

/// Tılsımlar (kalıcı, görünür etki).
/// kurtdisi: her karşılaşmada +1 güç · kartaltuyu: ilk tur +2 kart ·
/// kemer: +8 en çok can · nazar: ilk tur 7 blok · kimiz: karşılaşma sonrası +5 can ·
/// atestasi: ilk tur +1 enerji · kam: düşman 2 zehirle başlar · demirkaz: her tur +2 blok
const List<String> kDkRelics = ['kurtdisi', 'kartaltuyu', 'kemer', 'nazar', 'kimiz', 'atestasi', 'kam', 'demirkaz'];

class DkHero {
  final String key, card, relic;
  const DkHero(this.key, this.card, this.relic);
}

const List<DkHero> kDkHeroes = [
  DkHero('h_basat', 'basat', 'kurtdisi'),
  DkHero('h_beyrek', 'beyrek', 'kartaltuyu'),
  DkHero('h_bogac', 'bogac', 'kemer'),
  DkHero('h_dumrul', 'dumrul', 'nazar'),
];

/// Niyet: 0 saldırı, 1 çoklu saldırı, 2 blok, 3 güçlenme, 4 kara sis kartı, 5 zehir.
class DkIntent {
  final int kind, n, hits;
  const DkIntent(this.kind, this.n, [this.hits = 1]);
}

class DkFoe {
  final String key;
  final int hp;
  final List<DkIntent> pattern;

  /// 0 sıradan, 1 güçlü, 2 bekçi
  final int tier;
  const DkFoe(this.key, this.hp, this.pattern, {this.tier = 0});
}

const List<DkFoe> kDkFoes = [
  DkFoe('f_albasti', 22, [DkIntent(0, 6), DkIntent(4, 0), DkIntent(0, 8), DkIntent(2, 5)]),
  DkFoe('f_cor', 19, [DkIntent(5, 3), DkIntent(0, 5), DkIntent(2, 6), DkIntent(0, 6)]),
  DkFoe('f_karakus', 17, [DkIntent(1, 3, 2), DkIntent(0, 6), DkIntent(3, 1)]),
  DkFoe('f_abasi', 27, [DkIntent(2, 7), DkIntent(0, 9), DkIntent(4, 0), DkIntent(0, 7)]),
  DkFoe('f_cadi', 21, [DkIntent(5, 2), DkIntent(1, 2, 3), DkIntent(0, 7)]),
];

const List<DkFoe> kDkElites = [
  DkFoe('f_yelbegen', 44, [DkIntent(0, 11), DkIntent(2, 10), DkIntent(1, 5, 2), DkIntent(3, 2)], tier: 1),
  DkFoe('f_azman', 40, [DkIntent(0, 8), DkIntent(3, 2), DkIntent(0, 9), DkIntent(1, 4, 3)], tier: 1),
];

const List<DkFoe> kDkBosses = [
  DkFoe('f_tepegoz', 76, [DkIntent(0, 12), DkIntent(2, 12), DkIntent(1, 5, 3), DkIntent(3, 2), DkIntent(0, 18)], tier: 2),
  DkFoe('f_sahmaran', 70, [DkIntent(5, 4), DkIntent(0, 10), DkIntent(2, 10), DkIntent(1, 4, 3), DkIntent(5, 3)], tier: 2),
  DkFoe('f_erlik', 86, [DkIntent(4, 0), DkIntent(0, 12), DkIntent(1, 5, 3), DkIntent(3, 2), DkIntent(2, 14), DkIntent(0, 20)], tier: 2),
];

/// Harita düğümü türleri.
enum DkNode { fight, elite, rest, ozan, treasure, boss }

class DkMapNode {
  final int floor, index;
  final DkNode type;
  final List<int> next;

  /// Karşılaşmalarda düşman; hazine/güçlü düşmanda tılsım (önceden görünür).
  final DkFoe? foe;
  final String? relic;
  final int foeHp, foeAtk, offset;
  DkMapNode(this.floor, this.index, this.type, this.next, {this.foe, this.relic, this.foeHp = 0, this.foeAtk = 0, this.offset = 0});
}

/// Haritayı tohumdan kurar: [floors] kat (son kat bekçi). Her kat 2–3 düğüm.
List<List<DkMapNode>> dkMap(int seed, int d) {
  final r = SeededRandom(mixSeed([seed, 4401]));
  final floors = 6 + d ~/ 2;
  final widths = [for (var f = 0; f < floors; f++) f == floors - 1 ? 1 : (f == 0 ? 2 : 2 + r.nextInt(2))];
  final relics = [...kDkRelics];
  r.shuffle(relics);
  var ri = 0;
  final out = <List<DkMapNode>>[];
  for (var f = 0; f < floors; f++) {
    final row = <DkMapNode>[];
    final w = widths[f];
    for (var i = 0; i < w; i++) {
      DkNode t;
      if (f == floors - 1) {
        t = DkNode.boss;
      } else if (f == floors - 2) {
        t = DkNode.rest;
      } else if (f == 0) {
        t = DkNode.fight;
      } else {
        final roll = r.nextInt(100);
        if (f >= 2 && roll < 18) {
          t = DkNode.elite;
        } else if (f >= 2 && roll < 32) {
          t = DkNode.rest;
        } else if (roll < 42) {
          t = DkNode.ozan;
        } else if (f >= 3 && roll < 50) {
          t = DkNode.treasure;
        } else {
          t = DkNode.fight;
        }
      }
      // aynı katta en az bir sıradan karşılaşma (ocak katı ve bekçi hariç)
      if (i == w - 1 && f > 0 && f < floors - 2 && !row.any((n) => n.type == DkNode.fight)) t = DkNode.fight;
      DkFoe? foe;
      String? relic;
      if (t == DkNode.fight) foe = kDkFoes[r.nextInt(kDkFoes.length)];
      if (t == DkNode.elite) foe = kDkElites[r.nextInt(kDkElites.length)];
      if (t == DkNode.boss) foe = d >= 7 ? kDkBosses[2] : kDkBosses[r.nextInt(2)];
      if (t == DkNode.elite || t == DkNode.treasure) relic = relics[ri++ % relics.length];
      final scale = 1 + 0.05 * d + (foe != null && foe.tier == 0 ? 0.04 * f : 0.0);
      row.add(DkMapNode(f, i, t, [],
          foe: foe,
          relic: relic,
          foeHp: foe == null ? 0 : (foe.hp * scale).floor(),
          foeAtk: foe == null ? 0 : d ~/ 3 + (foe.tier == 0 ? f ~/ 3 : 0),
          offset: foe == null || foe.tier == 2 ? 0 : r.nextInt(foe.pattern.length)));
    }
    out.add(row);
  }
  // bağlantılar: her düğüm bir üst kattaki en yakın 1–2 düğüme
  for (var f = 0; f < floors - 1; f++) {
    final a = out[f], b = out[f + 1];
    for (final n in a) {
      final pos = a.length == 1 ? 0.5 : n.index / (a.length - 1);
      final near = (pos * (b.length - 1)).round();
      n.next.add(near);
      final alt = near + (r.nextInt(2) == 0 ? -1 : 1);
      if (alt >= 0 && alt < b.length && r.nextInt(3) > 0) n.next.add(alt);
      n.next.sort();
    }
    // üst kattaki her düğüme en az bir yol
    for (final m in b) {
      if (!a.any((n) => n.next.contains(m.index))) {
        final pos = b.length == 1 ? 0.5 : m.index / (b.length - 1);
        a[(pos * (a.length - 1)).round()].next
          ..add(m.index)
          ..sort();
      }
    }
  }
  return out;
}

/// Seferin tüm durumu.
class DkSim {
  final int seed, d, heroIndex;
  final List<List<DkMapNode>> map;
  final int rewardCount;
  final int startBlock;
  late SeededRandom r;
  final List<String> deck = [];
  final List<String> relics = [];
  int hp, maxHp;

  /// Bulunulan düğüm (kat -1: başlangıç).
  int floor = -1, node = 0;

  // karşılaşma
  List<String> draw = [], disc = [], hand = [], exh = [];
  int ehp = 0, ehpMax = 0, eblk = 0, estr = 0, weak = 0, epoison = 0, pstr = 0, turn = 0;
  int blk = 0, energy = 0, thorns = 0, ppoison = 0;

  /// 0 harita (yol seçimi), 1 savaş, 2 ödül kartı, 3 ocak, 4 ozan, 5 hazine, 6 bitti
  int phase = 0;
  List<String> offers = [];
  bool won = false, lost = false;
  int dealt = 0, cardsPlayed = 0, fightsWon = 0;

  DkSim(this.seed, this.d, {this.heroIndex = 0, int extraHp = 0, this.rewardCount = 3, this.startBlock = 0, List<String> extraCards = const []})
      : map = dkMap(seed, d),
        hp = 52 + extraHp,
        maxHp = 52 + extraHp {
    r = SeededRandom(mixSeed([seed, 78]));
    final h = kDkHeroes[heroIndex % kDkHeroes.length];
    deck.addAll(['kilic', 'kilic', 'kilic', 'kilic', 'kilic', 'kalkan', 'kalkan', 'kalkan', 'kalkan', h.card, ...extraCards]);
    _gainRelic(h.relic);
  }

  DkHero get hero => kDkHeroes[heroIndex % kDkHeroes.length];
  DkMapNode? get here => floor < 0 ? null : map[floor][node];
  bool has(String relic) => relics.contains(relic);

  /// Yol seçiminde gidilebilecek düğümler (bir üst kat).
  List<int> get choices {
    if (phase != 0) return const [];
    if (floor < 0) return [for (var i = 0; i < map[0].length; i++) i];
    if (floor >= map.length - 1) return const [];
    return here!.next;
  }

  void _gainRelic(String id) {
    if (relics.contains(id)) {
      maxHp += 4;
      hp += 4;
      return;
    }
    relics.add(id);
    if (id == 'kemer') {
      maxHp += 8;
      hp += 8;
    }
  }

  DkIntent get intent {
    final n = here!;
    return n.foe!.pattern[(n.offset + turn) % n.foe!.pattern.length];
  }

  /// Yol seç.
  void go(int i) {
    if (!choices.contains(i)) return;
    floor++;
    node = i;
    final n = here!;
    switch (n.type) {
      case DkNode.fight:
      case DkNode.elite:
      case DkNode.boss:
        _startFight();
      case DkNode.rest:
        phase = 3;
      case DkNode.ozan:
        phase = 4;
      case DkNode.treasure:
        phase = 5;
    }
  }

  void _startFight() {
    final n = here!;
    draw = [...deck];
    r.shuffle(draw);
    disc = [];
    exh = [];
    hand = [];
    ehp = n.foeHp;
    ehpMax = n.foeHp;
    eblk = 0;
    estr = 0;
    weak = 0;
    epoison = has('kam') ? 2 : 0;
    ppoison = 0;
    pstr = has('kurtdisi') ? 1 : 0;
    turn = 0;
    phase = 1;
    _startTurn();
  }

  void _startTurn() {
    blk = (turn == 0 ? startBlock + (has('nazar') ? 7 : 0) : 0) + (has('demirkaz') ? 2 : 0);
    energy = 3 + (turn == 0 && has('atestasi') ? 1 : 0);
    thorns = 0;
    if (ppoison > 0) {
      hp -= ppoison;
      ppoison--;
      if (hp <= 0) {
        phase = 6;
        lost = true;
        return;
      }
    }
    _draw(5 + (turn == 0 && has('kartaltuyu') ? 2 : 0));
  }

  void _draw(int k) {
    for (var i = 0; i < k; i++) {
      if (hand.length >= 10) return;
      if (draw.isEmpty) {
        if (disc.isEmpty) return;
        draw = disc;
        disc = [];
        r.shuffle(draw);
      }
      hand.add(draw.removeLast());
    }
  }

  int get foeAtk => here?.foeAtk ?? 0;

  int hitOf(DkIntent it) => math.max<int>(0, it.n + foeAtk + estr - (weak > 0 ? 3 : 0));

  /// Düşmanın bu tur vuracağı toplam hasar.
  int get incoming {
    final it = intent;
    if (it.kind == 0) return hitOf(it);
    if (it.kind == 1) return hitOf(it) * it.hits;
    return 0;
  }

  int dmgOf(DkCard k) => k.blkDmg ? blk : (k.dmg > 0 ? (k.dmg + pstr) * k.hits : 0);

  bool canPlay(int i) => phase == 1 && i >= 0 && i < hand.length && dkCard(hand[i]).cost <= energy;

  void play(int i) {
    if (!canPlay(i)) return;
    final id = hand.removeAt(i);
    final k = dkCard(id);
    energy -= k.cost;
    cardsPlayed++;
    if (k.attacks) {
      for (var h = 0; h < k.hits; h++) {
        final dd = k.blkDmg ? blk : k.dmg + pstr;
        dealt += dd;
        if (k.pierce) {
          ehp -= dd;
        } else {
          final a = math.min<int>(eblk, dd);
          eblk -= a;
          ehp -= dd - a;
        }
      }
    }
    blk += k.blk;
    pstr += k.str;
    weak += k.weak;
    epoison += k.poison;
    hp = math.min<int>(maxHp, hp + k.heal);
    energy += k.energy;
    thorns += k.thorns;
    (k.exhaust ? exh : disc).add(id);
    if (k.draw > 0) _draw(k.draw);
    if (ehp <= 0) _fightWon();
  }

  void _fightWon() {
    fightsWon++;
    final n = here!;
    if (has('kimiz')) hp = math.min<int>(maxHp, hp + 5);
    if (n.type == DkNode.boss) {
      phase = 6;
      won = true;
      return;
    }
    if (n.relic != null) _gainRelic(n.relic!);
    final opts = [...kDkPool];
    final rr = SeededRandom(mixSeed([seed, floor, node, 313]));
    rr.shuffle(opts);
    offers = opts.take(math.min<int>(rewardCount + (n.type == DkNode.elite ? 1 : 0), opts.length)).toList();
    phase = 2;
  }

  void endTurn() {
    if (phase != 1) return;
    disc.addAll(hand.where((c) => c != 'karasis'));
    exh.addAll(hand.where((c) => c == 'karasis'));
    hand = [];
    // düşmanın zehri
    if (epoison > 0) {
      ehp -= epoison;
      dealt += epoison;
      epoison--;
      if (ehp <= 0) {
        _fightWon();
        return;
      }
    }
    final it = intent;
    eblk = 0;
    if (it.kind == 0 || it.kind == 1) {
      final hits = it.kind == 1 ? it.hits : 1;
      for (var h = 0; h < hits; h++) {
        final dd = hitOf(it);
        final a = math.min<int>(blk, dd);
        blk -= a;
        hp -= dd - a;
        if (thorns > 0) ehp -= thorns;
      }
    } else if (it.kind == 2) {
      eblk = it.n + foeAtk;
    } else if (it.kind == 3) {
      estr += it.n;
    } else if (it.kind == 4) {
      disc.add('karasis');
    } else {
      ppoison += it.n + foeAtk ~/ 2;
    }
    if (weak > 0) weak--;
    if (hp <= 0) {
      phase = 6;
      lost = true;
      return;
    }
    if (ehp <= 0) {
      _fightWon();
      return;
    }
    turn++;
    if (turn > 40) {
      phase = 6;
      lost = true;
      return;
    }
    _startTurn();
  }

  /// Ödül: [i] teklif, -1 geç.
  void choose(int i) {
    if (phase != 2) return;
    if (i >= 0 && i < offers.length) deck.add(offers[i]);
    offers = [];
    phase = 0;
  }

  /// Ocak: dinlen (en çok canın %30'u).
  int get restHeal => (maxHp * 0.3).ceil();
  void rest() {
    if (phase != 3) return;
    hp = math.min<int>(maxHp, hp + restHeal);
    phase = 0;
  }

  /// Ocak: destedeki [i]. kartı dövüp güçlendir.
  bool canUpgrade(int i) => i >= 0 && i < deck.length && !dkUp(deck[i]);
  void upgrade(int i) {
    if (phase != 3 || !canUpgrade(i)) return;
    deck[i] = '${deck[i]}+';
    phase = 0;
  }

  /// Ozan: [i]. kartı desteden çıkar (yalnız kılıç/kalkan) ya da [i] = -1: +5 en çok can.
  bool canRemove(int i) => i >= 0 && i < deck.length && (dkBase(deck[i]) == 'kilic' || dkBase(deck[i]) == 'kalkan');
  void ozan(int i) {
    if (phase != 4) return;
    if (i >= 0) {
      if (!canRemove(i)) return;
      deck.removeAt(i);
    } else {
      maxHp += 5;
      hp += 5;
    }
    phase = 0;
  }

  /// Hazine: tılsımı al.
  void treasure() {
    if (phase != 5) return;
    _gainRelic(here!.relic!);
    phase = 0;
  }

  // ------------------------------------------------------------ bot

  double score(String id) {
    final k = dkCard(id);
    final inc = incoming - blk;
    var s = 0.0;
    if (k.draw > 0 || k.energy > 0) s += 50;
    if (dkBase(id) == 'karasis') s = energy >= 2 ? -5.0 : -20.0;
    if (k.str > 0 && turn <= 1) s += 30;
    if (k.weak > 0 && intent.kind <= 1) s += 18;
    if (k.poison > 0) s += k.poison * (ehp > 25 ? 4.0 : 1.5);
    if (k.heal > 0) s += hp < maxHp - 8 ? 20 : -30;
    final d0 = dmgOf(k);
    if (d0 >= ehp + (k.pierce ? 0 : eblk)) s += 100;
    if (inc > 0 && k.blk > 0) s += 10 + math.min<int>(inc, k.blk) * 3;
    s += d0 * (inc <= 0 ? 1.2 : 0.8);
    if (k.blk > 0 && inc <= 0) s += k.blk * 0.3;
    if (k.thorns > 0 && intent.kind <= 1) s += k.thorns * (intent.kind == 1 ? intent.hits : 1) * 2;
    return s / (k.cost + 0.6);
  }

  int botCard() {
    var best = -1;
    var bv = -1e9;
    for (var i = 0; i < hand.length; i++) {
      if (!canPlay(i)) continue;
      final v = score(hand[i]);
      if (v > bv) {
        bv = v;
        best = i;
      }
    }
    if (best < 0 || bv < -10) return -1;
    if (bv <= 0 && dkBase(hand[best]) == 'karasis') return -1;
    return best;
  }

  int botReward() {
    if (offers.isEmpty) return -1;
    var best = 0;
    for (var i = 1; i < offers.length; i++) {
      if ((kDkRank[offers[i]] ?? 0) > (kDkRank[offers[best]] ?? 0)) best = i;
    }
    return best;
  }

  int _nodeValue(DkMapNode n) {
    final ratio = hp / maxHp;
    return switch (n.type) {
      DkNode.rest => ratio < 0.55 ? 90 : 40,
      DkNode.elite => ratio > 0.75 ? 80 : (ratio > 0.55 ? 30 : -50),
      DkNode.treasure => 85,
      DkNode.ozan => 55,
      DkNode.fight => ratio > 0.4 ? 60 : 20,
      DkNode.boss => 100,
    };
  }

  int botPath() {
    final c = choices;
    if (c.isEmpty) return -1;
    final row = map[floor + 1];
    var best = c.first;
    for (final i in c) {
      if (_nodeValue(row[i]) > _nodeValue(row[best])) best = i;
    }
    return best;
  }

  /// Ocakta: güçlendirilecek kart (-1: dinlen).
  int botRest() {
    if (hp < maxHp * 0.6) return -1;
    var best = -1;
    for (var i = 0; i < deck.length; i++) {
      if (!canUpgrade(i)) continue;
      if (best < 0 || (kDkRank[deck[i]] ?? 0) > (kDkRank[deck[best]] ?? 0)) best = i;
    }
    return best;
  }

  int botOzan() {
    for (var i = 0; i < deck.length; i++) {
      if (dkBase(deck[i]) == 'kalkan') return i;
    }
    for (var i = 0; i < deck.length; i++) {
      if (canRemove(i)) return i;
    }
    return -1;
  }

  void botStep() {
    switch (phase) {
      case 0:
        go(botPath());
      case 1:
        final c = botCard();
        if (c < 0) {
          endTurn();
        } else {
          play(c);
        }
      case 2:
        choose(botReward());
      case 3:
        final u = botRest();
        if (u < 0) {
          rest();
        } else {
          upgrade(u);
        }
      case 4:
        ozan(botOzan());
      case 5:
        treasure();
    }
  }

  /// Bot sonuna kadar oynar.
  bool botRun({int limit = 6000}) {
    var g = 0;
    while (phase != 6 && g++ < limit) {
      botStep();
    }
    return won;
  }
}
