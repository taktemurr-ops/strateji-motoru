import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:studio_core/app/services/audio.dart';
import 'package:studio_core/core/rng.dart';
import 'package:studio_core/core/stats.dart';

import '../core.dart';
import '../texts.dart';
import 'destan_logic.dart';

/// Destan Kartları: dallanan yol haritası, kahraman seçimi, tılsımlar,
/// ocakta kart dövme, ozanla deste sadeleştirme ve destan bekçileri.
class DestanPuzzle extends SPuzzle {
  final int seed, d;
  const DestanPuzzle(this.seed, this.d);
}

class DestanKind extends StratejiKind {
  @override
  String get id => 'destan';
  const DestanKind();

  @override
  SPuzzle? make(int d, SeededRandom r) => DestanPuzzle(r.nextUint32(), d);

  /// Bot ilk kahramanla (Basat) ve temel donanımla seferi bitirebiliyor mu?
  @override
  bool check(SPuzzle p) => p is DestanPuzzle && DkSim(p.seed, p.d).botRun();

  @override
  List<Perk> get perks => const [
        Perk(3, Icons.favorite, 'pMaxHp', 6),
        Perk(10, Icons.add_card, 'pChoice', 1),
        Perk(20, Icons.favorite, 'pMaxHp', 6),
        Perk(35, Icons.style, 'pCards', 1),
        Perk(50, Icons.shield, 'pBlock', 4),
      ];

  @override
  List<GameStat> get stats => const [
        GameStat('runs_won', 'Kazanılan sefer', 'Runs won', scale: 10),
        GameStat('flawless', 'Kusursuz sefer', 'Flawless runs', scale: 10),
        GameStat('cards_played', 'Oynanan kart', 'Cards played', scale: 100),
        GameStat('bosses', 'Yenilen destan bekçisi', 'Guardians defeated', scale: 10),
      ];

  @override
  Widget build(StratejiPlay play) => _DkView(play: play);
}

/// Oyunun kendi renkleri: gece bozkırı, keçe ve yün kırmızısı.
class DkColors {
  static const night = Color(0xFF1B2140);
  static const steppe = Color(0xFF3B3A5A);
  static const felt = Color(0xFFF2E6CC);
  static const wool = Color(0xFFB3322E);
  static const turq = Color(0xFF2A8C8C);
  static const ink = Color(0xFF2A2320);
  static const gold = Color(0xFFE0A93B);
}

IconData dkIntentIcon(int kind) => switch (kind) {
      0 => Icons.local_fire_department,
      1 => Icons.whatshot,
      2 => Icons.shield,
      3 => Icons.fitness_center,
      4 => Icons.cloud,
      _ => Icons.coronavirus,
    };

IconData dkNodeIcon(DkNode t) => switch (t) {
      DkNode.fight => Icons.sports_kabaddi,
      DkNode.elite => Icons.local_fire_department,
      DkNode.rest => Icons.fireplace,
      DkNode.ozan => Icons.music_note,
      DkNode.treasure => Icons.diamond,
      DkNode.boss => Icons.whatshot,
    };

String dkNodeKey(DkNode t) => switch (t) {
      DkNode.fight => 'n_fight',
      DkNode.elite => 'n_elite',
      DkNode.rest => 'n_rest',
      DkNode.ozan => 'n_ozan',
      DkNode.treasure => 'n_treasure',
      DkNode.boss => 'n_boss',
    };

IconData dkRelicIcon(String id) => switch (id) {
      'kurtdisi' => Icons.pets,
      'kartaltuyu' => Icons.air,
      'kemer' => Icons.circle_outlined,
      'nazar' => Icons.remove_red_eye,
      'kimiz' => Icons.local_drink,
      'atestasi' => Icons.bolt,
      'kam' => Icons.spa,
      _ => Icons.hardware,
    };

class _DkView extends StatefulWidget {
  final StratejiPlay play;
  const _DkView({required this.play});
  @override
  State<_DkView> createState() => _DkViewState();
}

class _DkViewState extends State<_DkView> with Clock, MetaLoader {
  DkSim? s;
  int hints = 0;
  int hinted = -2;
  bool legend = false, deckOpen = false;

  StratejiPlay get p => widget.play;
  DestanPuzzle get z => p.puzzle as DestanPuzzle;

  DkSim _fresh(int hero) => DkSim(z.seed, z.d,
      heroIndex: hero,
      extraHp: (p.has(usta, 0) ? 6 : 0) + (p.has(usta, 2) ? 6 : 0),
      rewardCount: p.has(usta, 1) ? 4 : 3,
      startBlock: p.has(usta, 4) ? 4 : 0,
      extraCards: p.has(usta, 3) ? const ['tulpar'] : const []);

  @override
  void initState() {
    super.initState();
    startClock();
    loadMeta(p.gameId, () {});
  }

  void _pickHero(int i) {
    setState(() {
      started = true;
      s = _fresh(i);
    });
    p.sfx(Sfx.place);
  }

  void _after(int ehpBefore, int hpBefore) {
    final s = this.s!;
    hinted = -2;
    if (s.won) {
      ended = true;
      p.sfx(Sfx.win);
      final stars = starsByHealth(s.hp, s.maxHp) - (hints > 0 ? 1 : 0);
      later(600, () => p.win(score: s.dealt + s.hp * 5 + p.d * 40, stars: stars, seconds: seconds, moves: s.cardsPlayed, hints: hints, stats: {'cards_played': s.cardsPlayed, 'bosses': 1}));
    } else if (s.lost) {
      ended = true;
      later(700, () => p.lose(score: s.dealt, seconds: seconds, moves: s.cardsPlayed, stats: {'cards_played': s.cardsPlayed}));
    } else if (s.phase == 2 || s.phase == 5) {
      p.sfx(Sfx.coin);
    } else if (s.hp < hpBefore) {
      p.sfx(Sfx.error);
    } else if (s.ehp < ehpBefore) {
      p.sfx(Sfx.clear);
    } else {
      p.sfx(Sfx.place);
    }
    setState(() {});
  }

  void _act(void Function(DkSim s) f) {
    final s = this.s;
    if (ended || s == null) return;
    final e = s.ehp, h = s.hp;
    f(s);
    _after(e, h);
  }

  Future<void> _hint() async {
    final s = this.s;
    if (ended || s == null) return;
    final ok = await p.ctx.requestHint();
    if (!ok || !mounted) return;
    setState(() {
      hints++;
      hinted = switch (s.phase) {
        0 => s.botPath(),
        1 => s.botCard(),
        2 => s.botReward(),
        3 => s.botRest(),
        4 => s.botOzan(),
        _ => -2,
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    final lang = p.lang;
    final s = this.s;
    if (s == null) return _heroPick(lang);
    final status = s.phase == 1
        ? '${st(lang, 'deck')} ${s.draw.length} · ${st(lang, 'discard')} ${s.disc.length}'
        : '${st(lang, 'floor')} ${s.floor + 1}/${s.map.length} · ${st(lang, 'deck')} ${s.deck.length}';
    return Stack(children: [
      const Positioned.fill(child: CustomPaint(painter: _SteppePainter())),
      SScreen(
        bar: SBar(lang: lang, left: '♥ ${s.hp}/${s.maxHp}', status: status, onHint: ended || s.phase == 5 ? null : _hint, extra: [
          IconButton(tooltip: st(lang, 'deck'), onPressed: () => setState(() => deckOpen = !deckOpen), icon: const Icon(Icons.style)),
          IconButton(tooltip: st(lang, 'legend'), onPressed: () => setState(() => legend = !legend), icon: const Icon(Icons.help_outline)),
        ]),
        top: _relicStrip(lang, s),
        board: Stack(children: [
          if (s.phase == 1) _combat(lang, s) else _map(lang, s),
          if (s.phase == 2) _reward(lang, s),
          if (s.phase == 3) _rest(lang, s),
          if (s.phase == 4) _ozan(lang, s),
          if (s.phase == 5) _treasure(lang, s),
          if (deckOpen) _deck(lang, s),
          if (legend) _legend(lang),
        ]),
        bottom: s.phase == 1
            ? Align(
                heightFactor: 1,
                child: SizedBox(
                width: 480,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: DkColors.wool, foregroundColor: Colors.white),
                  onPressed: ended ? null : () => _act((s) => s.endTurn()),
                  icon: Icon(hinted == -1 ? Icons.lightbulb : Icons.skip_next),
                  label: Text(st(lang, 'endTurn')),
                ),
              ))
            : null,
      ),
    ]);
  }

  // ---------------------------------------------------------------- kahraman

  Widget _heroPick(String lang) => Stack(children: [
        const Positioned.fill(child: CustomPaint(painter: _SteppePainter())),
        Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(st(lang, 'dk_hero'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Colors.white)),
              const SizedBox(height: 4),
              PerkStrip(lang: lang, perks: p.perks, usta: usta),
              const SizedBox(height: 10),
              Wrap(alignment: WrapAlignment.center, spacing: 10, runSpacing: 10, children: [
                for (var i = 0; i < kDkHeroes.length; i++)
                  Semantics(
                    button: true,
                    label: st(lang, kDkHeroes[i].key),
                    child: GestureDetector(
                      onTap: () => _pickHero(i),
                      child: Container(
                        width: 168,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: DkColors.steppe.withValues(alpha: 0.92),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: DkColors.gold, width: 1.5),
                        ),
                        child: Column(children: [
                          SizedBox(width: 72, height: 72, child: CustomPaint(painter: _HeroPainter(i))),
                          Text(st(lang, kDkHeroes[i].key), textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: Colors.white)),
                          const SizedBox(height: 6),
                          DkCardView(id: kDkHeroes[i].card, lang: lang, playable: true, highlight: false, str: 0, small: true, onTap: () => _pickHero(i)),
                          const SizedBox(height: 6),
                          _relicLine(lang, kDkHeroes[i].relic),
                        ]),
                      ),
                    ),
                  ),
              ]),
            ]),
          ),
        ),
      ]);

  Widget _relicLine(String lang, String id) => Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(dkRelicIcon(id), size: 16, color: DkColors.gold),
        const SizedBox(width: 4),
        Flexible(child: Text(st(lang, 'r_$id'), style: const TextStyle(fontSize: 12, color: Colors.white70))),
      ]);

  Widget _relicStrip(String lang, DkSim s) => SizedBox(
        height: 30,
        child: ListView(scrollDirection: Axis.horizontal, children: [
          for (final r in s.relics)
            Tooltip(
              message: st(lang, 'r_$r'),
              child: Container(
                margin: const EdgeInsetsDirectional.only(end: 6),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(color: DkColors.gold.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(12), border: Border.all(color: DkColors.gold)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(dkRelicIcon(r), size: 15, color: DkColors.gold),
                  const SizedBox(width: 4),
                  Text(st(lang, 'r_$r').split(':').first, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white)),
                ]),
              ),
            ),
        ]),
      );

  // ---------------------------------------------------------------- harita

  static const double _mw = 100;
  double _mh(DkSim s) => 14.0 * s.map.length + 8;
  Offset _pos(DkSim s, int f, int i) {
    final n = s.map[f].length;
    final x = n == 1 ? _mw / 2 : 18 + (_mw - 36) * i / (n - 1);
    return Offset(x, _mh(s) - 8 - 14.0 * f);
  }

  Widget _map(String lang, DkSim s) {
    final ch = s.choices;
    return Column(children: [
      Text(st(lang, 'dk_path'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: Colors.white)),
      Expanded(
        child: TapCanvas(
          w: _mw,
          h: _mh(s),
          semantics: st(lang, 'dk_path'),
          paint: (c) => _paintMap(c, s, ch),
          onTap: (o) {
            if (s.phase != 0) return;
            for (final i in ch) {
              if ((o - _pos(s, s.floor + 1, i)).distance < 7) {
                _act((s) => s.go(i));
                return;
              }
            }
          },
        ),
      ),
      Wrap(alignment: WrapAlignment.center, spacing: 10, runSpacing: 2, children: [
        for (final t in DkNode.values)
          Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(dkNodeIcon(t), size: 14, color: _nodeColor(t)),
            const SizedBox(width: 3),
            Text(st(lang, dkNodeKey(t)).split('(').first.split(':').first.trim(), style: const TextStyle(fontSize: 11, color: Colors.white70)),
          ]),
      ]),
    ]);
  }

  Color _nodeColor(DkNode t) => switch (t) {
        DkNode.fight => const Color(0xFFE8D5B0),
        DkNode.elite => const Color(0xFFE5674F),
        DkNode.rest => const Color(0xFFF0A33A),
        DkNode.ozan => const Color(0xFF7FC8C0),
        DkNode.treasure => DkColors.gold,
        DkNode.boss => const Color(0xFFD23C3C),
      };

  void _paintMap(Canvas c, DkSim s, List<int> ch) {
    for (var f = 0; f < s.map.length - 1; f++) {
      for (final n in s.map[f]) {
        for (final j in n.next) {
          final walked = f <= s.floor && n.index == (f == s.floor ? s.node : -9);
          c.drawLine(_pos(s, f, n.index), _pos(s, f + 1, j), stroke(walked ? DkColors.gold : Colors.white24, walked ? 1.2 : 0.7));
        }
      }
    }
    for (var f = 0; f < s.map.length; f++) {
      for (final n in s.map[f]) {
        final o = _pos(s, f, n.index);
        final here = f == s.floor && n.index == s.node;
        final can = f == s.floor + 1 && ch.contains(n.index);
        final past = f <= s.floor && !here;
        final r = n.type == DkNode.boss ? 6.5 : 4.6;
        if (can) c.drawCircle(o, r + 1.8, fill((hinted == n.index ? DkColors.gold : Colors.white).withValues(alpha: 0.5)));
        c.drawCircle(o, r, fill(past ? const Color(0xFF55597A) : DkColors.night));
        c.drawCircle(o, r, stroke(here ? DkColors.gold : _nodeColor(n.type), here ? 1.4 : 0.8));
        _icon(c, dkNodeIcon(n.type), o, r * 1.2, past ? Colors.white38 : _nodeColor(n.type));
        if (n.relic != null && !past) _icon(c, dkRelicIcon(n.relic!), o + Offset(r + 2.5, -r + 1), 3.6, DkColors.gold);
      }
    }
  }

  void _icon(Canvas c, IconData i, Offset o, double size, Color col) {
    final tp = TextPainter(
      text: TextSpan(text: String.fromCharCode(i.codePoint), style: TextStyle(fontFamily: i.fontFamily, package: i.fontPackage, fontSize: size, color: col)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, o - Offset(tp.width / 2, tp.height / 2));
  }

  // ---------------------------------------------------------------- savaş

  Widget _combat(String lang, DkSim s) => Column(children: [
        Expanded(flex: 5, child: _foe(lang, s)),
        const SizedBox(height: 6),
        _playerRow(s),
        const SizedBox(height: 6),
        Expanded(flex: 6, child: _hand(lang, s)),
      ]);

  Widget _foe(String lang, DkSim s) {
    final n = s.here!;
    final f = n.foe!;
    final it = s.intent;
    final ratio = clampD(s.ehp / math.max(1, s.ehpMax), 0, 1);
    final label = switch (it.kind) {
      0 => '${s.hitOf(it)}',
      1 => '${s.hitOf(it)}×${it.hits}',
      2 => '${it.n + s.foeAtk}',
      3 => '+${it.n}',
      5 => '${it.n + s.foeAtk ~/ 2}',
      _ => '',
    };
    return Column(children: [
      Text('${st(lang, f.key)}${f.tier == 2 ? ' ★' : (f.tier == 1 ? ' ◆' : '')}',
          textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: Colors.white)),
      const SizedBox(height: 4),
      Wrap(alignment: WrapAlignment.center, spacing: 12, children: [
        IconNum(dkIntentIcon(it.kind), label, color: it.kind <= 1 || it.kind == 5 ? SColors.bad : SColors.accent, size: 16),
        if (s.eblk > 0) IconNum(Icons.shield, '${s.eblk}', color: SColors.accent),
        if (s.estr > 0) IconNum(Icons.fitness_center, '${s.estr}', color: SColors.bad),
        if (s.weak > 0) IconNum(Icons.trending_down, '${s.weak}', color: SColors.good),
        if (s.epoison > 0) IconNum(Icons.coronavirus, '${s.epoison}', color: SColors.good),
      ]),
      Expanded(child: TapCanvas(w: 100, h: 70, paint: (c) => paintDkFoe(c, f), semantics: st(lang, f.key))),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 30),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(value: ratio, minHeight: 10, color: DkColors.wool, backgroundColor: Colors.black26),
        ),
      ),
      Text('${math.max<int>(0, s.ehp)}/${s.ehpMax}', style: const TextStyle(fontSize: 12, color: Colors.white70)),
    ]);
  }

  Widget _playerRow(DkSim s) => Wrap(alignment: WrapAlignment.center, spacing: 16, children: [
        IconNum(Icons.bolt, '${s.energy}/3', color: SColors.gold, size: 18),
        IconNum(Icons.shield, '${s.blk}', color: SColors.accent, size: 18),
        if (s.pstr > 0) IconNum(Icons.fitness_center, '${s.pstr}', color: SColors.good, size: 18),
        if (s.thorns > 0) IconNum(Icons.grass, '${s.thorns}', color: SColors.good, size: 18),
        if (s.ppoison > 0) IconNum(Icons.coronavirus, '${s.ppoison}', color: SColors.bad, size: 18),
      ]);

  Widget _hand(String lang, DkSim s) => SingleChildScrollView(
        child: Wrap(alignment: WrapAlignment.center, spacing: 6, runSpacing: 6, children: [
          for (var i = 0; i < s.hand.length; i++)
            DkCardView(id: s.hand[i], lang: lang, playable: s.canPlay(i), highlight: hinted == i, str: s.pstr, onTap: () {
              if (!s.canPlay(i)) {
                p.sfx(Sfx.error);
                return;
              }
              _act((s) => s.play(i));
            }),
        ]),
      );

  // ---------------------------------------------------------------- paneller

  Widget _reward(String lang, DkSim s) => SPanel(title: st(lang, 'reward'), children: [
        if (s.here?.relic != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: _relicLine(lang, s.here!.relic!)),
        Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
          for (var i = 0; i < s.offers.length; i++)
            DkCardView(id: s.offers[i], lang: lang, playable: true, highlight: hinted == i, str: 0, onTap: () => _act((s) => s.choose(i))),
        ]),
        TextButton(onPressed: () => _act((s) => s.choose(-1)), child: Text(st(lang, 'skip'))),
      ]);

  Widget _cardGrid(String lang, DkSim s, bool Function(int) ok, void Function(int) tap) => ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 300),
        child: SingleChildScrollView(
          child: Wrap(alignment: WrapAlignment.center, spacing: 6, runSpacing: 6, children: [
            for (var i = 0; i < s.deck.length; i++)
              if (ok(i)) DkCardView(id: s.deck[i], lang: lang, playable: true, highlight: hinted == i, str: 0, small: true, onTap: () => tap(i)),
          ]),
        ),
      );

  Widget _rest(String lang, DkSim s) => SPanel(title: st(lang, 'n_rest'), children: [
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: hinted == -1 ? DkColors.gold : DkColors.turq),
          onPressed: () => _act((s) => s.rest()),
          icon: const Icon(Icons.fireplace),
          label: Text('${st(lang, 'dk_rest')} (+${math.min(s.restHeal, s.maxHp - s.hp)} ♥)'),
        ),
        const SizedBox(height: 10),
        Text(st(lang, 'dk_forge'), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70)),
        const SizedBox(height: 6),
        _cardGrid(lang, s, s.canUpgrade, (i) => _act((s) => s.upgrade(i))),
      ]);

  Widget _ozan(String lang, DkSim s) => SPanel(title: st(lang, 'n_ozan'), children: [
        Text(st(lang, 'dk_remove'), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70)),
        const SizedBox(height: 6),
        _cardGrid(lang, s, s.canRemove, (i) => _act((s) => s.ozan(i))),
        const SizedBox(height: 8),
        OutlinedButton.icon(onPressed: () => _act((s) => s.ozan(-1)), icon: const Icon(Icons.favorite, color: SColors.good), label: Text(st(lang, 'dk_maxhp'))),
      ]);

  Widget _treasure(String lang, DkSim s) => SPanel(title: st(lang, 'n_treasure'), children: [
        Icon(dkRelicIcon(s.here!.relic!), size: 48, color: DkColors.gold),
        const SizedBox(height: 6),
        Text(st(lang, 'r_${s.here!.relic!}'), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        FilledButton(onPressed: () => _act((s) => s.treasure()), child: Text(st(lang, 'dk_take'))),
      ]);

  Widget _deck(String lang, DkSim s) => GestureDetector(
        onTap: () => setState(() => deckOpen = false),
        child: SPanel(title: '${st(lang, 'deck')} (${s.deck.length})', children: [
          _cardGrid(lang, s, (_) => true, (_) => setState(() => deckOpen = false)),
        ]),
      );

  Widget _legend(String lang) => GestureDetector(
        onTap: () => setState(() => legend = false),
        child: SPanel(title: st(lang, 'legend'), children: [
          for (final e in const [
            (Icons.local_fire_department, 'kDamage'),
            (Icons.shield, 'kBlock'),
            (Icons.style, 'kDraw'),
            (Icons.bolt, 'kEnergy'),
            (Icons.favorite, 'kHeal'),
            (Icons.fitness_center, 'kStrength'),
            (Icons.trending_down, 'kWeak'),
            (Icons.coronavirus, 'dk_poison'),
            (Icons.arrow_forward, 'kPierce'),
            (Icons.grass, 'kThorns'),
            (Icons.hourglass_bottom, 'kExhaust'),
            (Icons.cloud, 'dkc_karasis'),
          ])
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(children: [Icon(e.$1, size: 18, color: Colors.white), const SizedBox(width: 8), Expanded(child: Text(st(lang, e.$2), style: const TextStyle(color: Colors.white)))]),
            ),
        ]),
      );
}

/// Gece bozkırı: yıldızlar, uzak dağlar, otağ.
class _SteppePainter extends CustomPainter {
  const _SteppePainter();
  @override
  void paint(Canvas c, Size size) {
    final r = Offset.zero & size;
    c.drawRect(r, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF141936), Color(0xFF2B2D52), Color(0xFF3F3550)]).createShader(r));
    final rnd = math.Random(7);
    for (var i = 0; i < 70; i++) {
      c.drawCircle(Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height * 0.55), rnd.nextDouble() * 1.3 + 0.3, fill(Colors.white.withValues(alpha: 0.25 + rnd.nextDouble() * 0.4)));
    }
    final m = Path()..moveTo(0, size.height * 0.78);
    for (var i = 0; i <= 8; i++) {
      m.lineTo(size.width * i / 8, size.height * (i.isEven ? 0.72 : 0.66) + rnd.nextDouble() * 18);
    }
    m
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    c.drawPath(m, fill(const Color(0xFF242540)));
    final ground = Rect.fromLTWH(0, size.height * 0.84, size.width, size.height * 0.16);
    c.drawRect(ground, fill(const Color(0xFF1E1F36)));
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

/// Kahraman amblemi: keçe üzerinde yün işleme gibi basit biçimler.
class _HeroPainter extends CustomPainter {
  final int i;
  const _HeroPainter(this.i);
  @override
  void paint(Canvas c, Size s) {
    final o = Offset(s.width / 2, s.height / 2);
    final rr = s.shortestSide / 2;
    c.drawCircle(o, rr, fill(DkColors.felt));
    c.drawCircle(o, rr - 3, stroke(DkColors.wool, 3));
    final ink = fill(DkColors.ink);
    switch (i) {
      case 0: // yay ve ok
        c.drawArc(Rect.fromCircle(center: o, radius: rr * 0.55), -math.pi / 2, math.pi, false, stroke(DkColors.ink, 3));
        c.drawLine(o + Offset(0, -rr * 0.55), o + Offset(0, rr * 0.55), stroke(DkColors.ink, 1.2));
        c.drawLine(o + Offset(-rr * 0.6, 0), o + Offset(rr * 0.65, 0), stroke(DkColors.wool, 2));
        c.drawPath(Path()..moveTo(o.dx + rr * 0.7, o.dy)..lineTo(o.dx + rr * 0.5, o.dy - 5)..lineTo(o.dx + rr * 0.5, o.dy + 5)..close(), fill(DkColors.wool));
      case 1: // kopuz
        c.drawOval(Rect.fromCenter(center: o + Offset(0, rr * 0.2), width: rr * 0.8, height: rr * 0.9), ink);
        c.drawRect(Rect.fromCenter(center: o + Offset(0, -rr * 0.4), width: 5, height: rr * 0.8), ink);
        for (var k = -1; k <= 1; k++) {
          c.drawLine(o + Offset(k * 3.0, -rr * 0.75), o + Offset(k * 3.0, rr * 0.5), stroke(DkColors.gold, 0.8));
        }
      case 2: // boğa boynuzu
        final path = Path()
          ..moveTo(o.dx - rr * 0.7, o.dy - rr * 0.4)
          ..quadraticBezierTo(o.dx - rr * 0.5, o.dy + rr * 0.3, o.dx, o.dy + rr * 0.15)
          ..quadraticBezierTo(o.dx + rr * 0.5, o.dy + rr * 0.3, o.dx + rr * 0.7, o.dy - rr * 0.4);
        c.drawPath(path, stroke(DkColors.ink, 5));
        c.drawCircle(o + Offset(0, rr * 0.3), rr * 0.25, ink);
      default: // köprü
        c.drawArc(Rect.fromCenter(center: o + Offset(0, rr * 0.35), width: rr * 1.3, height: rr * 0.9), math.pi, math.pi, false, stroke(DkColors.ink, 4));
        c.drawLine(o + Offset(-rr * 0.7, -rr * 0.1), o + Offset(rr * 0.7, -rr * 0.1), stroke(DkColors.ink, 3));
        c.drawCircle(o + Offset(0, -rr * 0.45), rr * 0.18, fill(DkColors.wool));
    }
  }

  @override
  bool shouldRepaint(covariant _HeroPainter old) => old.i != i;
}

/// Düşman çizimleri (100×70 dünyası, ortada).
void paintDkFoe(Canvas c, DkFoe f) {
  const o = Offset(50, 38);
  final k = f.tier == 2 ? 1.25 : (f.tier == 1 ? 1.1 : 1.0);
  c.drawOval(Rect.fromCenter(center: o + Offset(0, 28 * k), width: 56 * k, height: 8), fill(const Color(0x55000000)));
  void eyes(Offset at, [Color col = const Color(0xFFFFE08A)]) {
    c.drawCircle(at + const Offset(-5, 0), 2.4, fill(col));
    c.drawCircle(at + const Offset(5, 0), 2.4, fill(col));
  }

  switch (f.key) {
    case 'f_albasti': // uzun saçlı gölge
      final hair = Path()
        ..moveTo(o.dx - 16, o.dy - 20)
        ..quadraticBezierTo(o.dx, o.dy - 34, o.dx + 16, o.dy - 20)
        ..lineTo(o.dx + 22, o.dy + 26)
        ..lineTo(o.dx - 22, o.dy + 26)
        ..close();
      c.drawPath(hair, fill(const Color(0xFF8A3B5A)));
      c.drawOval(Rect.fromCenter(center: o + const Offset(0, -12), width: 20, height: 24), fill(const Color(0xFFD9C3B0)));
      eyes(o + const Offset(0, -13), const Color(0xFF8A1C1C));
    case 'f_cor': // yeşil hastalık bulutu
      for (final d in const [Offset(-14, 6), Offset(0, -6), Offset(14, 6), Offset(0, 14), Offset(-6, 2)]) {
        c.drawCircle(o + d, 14, fill(const Color(0xAA6E9B3C)));
      }
      eyes(o + const Offset(0, 2), const Color(0xFFF2F28A));
    case 'f_karakus':
      final w = Path()
        ..moveTo(o.dx - 34, o.dy - 12)
        ..quadraticBezierTo(o.dx - 10, o.dy - 4, o.dx, o.dy + 6)
        ..quadraticBezierTo(o.dx + 10, o.dy - 4, o.dx + 34, o.dy - 12)
        ..quadraticBezierTo(o.dx + 12, o.dy + 16, o.dx, o.dy + 18)
        ..quadraticBezierTo(o.dx - 12, o.dy + 16, o.dx - 34, o.dy - 12)
        ..close();
      c.drawPath(w, fill(const Color(0xFF2B2B33)));
      c.drawCircle(o + const Offset(0, -2), 7, fill(const Color(0xFF2B2B33)));
      c.drawPath(Path()..moveTo(o.dx - 3, o.dy + 1)..lineTo(o.dx + 3, o.dy + 1)..lineTo(o.dx, o.dy + 8)..close(), fill(DkColors.gold));
      eyes(o + const Offset(0, -3), const Color(0xFFE5674F));
    case 'f_abasi': // boynuzlu karanlık
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: o + const Offset(0, 6), width: 38, height: 44), const Radius.circular(12)), fill(const Color(0xFF3A2E4A)));
      for (final sx in const [-1.0, 1.0]) {
        c.drawPath(Path()..moveTo(o.dx + sx * 10, o.dy - 14)..quadraticBezierTo(o.dx + sx * 24, o.dy - 24, o.dx + sx * 20, o.dy - 34)..lineTo(o.dx + sx * 14, o.dy - 16)..close(), fill(const Color(0xFFCBB89A)));
      }
      eyes(o + const Offset(0, -4), const Color(0xFFE5674F));
    case 'f_cadi': // asalı yaşlı cadı
      c.drawPath(Path()..moveTo(o.dx - 18, o.dy + 26)..lineTo(o.dx, o.dy - 18)..lineTo(o.dx + 18, o.dy + 26)..close(), fill(const Color(0xFF4A3A6A)));
      c.drawCircle(o + const Offset(0, -14), 9, fill(const Color(0xFF9FB58A)));
      c.drawLine(o + const Offset(22, -22), o + const Offset(22, 28), stroke(const Color(0xFF7A5A3A), 2.5));
      c.drawCircle(o + const Offset(22, -24), 4, fill(const Color(0xFF7FC8C0)));
      eyes(o + const Offset(0, -15), const Color(0xFFFFE08A));
    case 'f_yelbegen': // üç başlı dev
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: o + const Offset(0, 10), width: 48 * k, height: 40 * k), const Radius.circular(14)), fill(const Color(0xFF6B5A3E)));
      for (final dx in const [-16.0, 0.0, 16.0]) {
        c.drawCircle(o + Offset(dx * k, -16 * k + (dx == 0 ? -4 : 0)), 8 * k, fill(const Color(0xFF8A7650)));
        c.drawCircle(o + Offset(dx * k - 2.5, -16 * k + (dx == 0 ? -4 : 0)), 1.6, fill(DkColors.gold));
        c.drawCircle(o + Offset(dx * k + 2.5, -16 * k + (dx == 0 ? -4 : 0)), 1.6, fill(DkColors.gold));
      }
    case 'f_azman': // boğa
      c.drawOval(Rect.fromCenter(center: o + const Offset(0, 8), width: 50 * k, height: 34 * k), fill(const Color(0xFF5A3524)));
      c.drawOval(Rect.fromCenter(center: o + const Offset(0, -6), width: 26 * k, height: 24 * k), fill(const Color(0xFF6E4430)));
      for (final sx in const [-1.0, 1.0]) {
        c.drawPath(Path()..moveTo(o.dx + sx * 10, o.dy - 12)..quadraticBezierTo(o.dx + sx * 30, o.dy - 16, o.dx + sx * 26, o.dy - 32), stroke(const Color(0xFFEDE0C8), 4));
      }
      c.drawCircle(o + const Offset(0, 2), 3, stroke(DkColors.gold, 1.2));
      eyes(o + const Offset(0, -8), const Color(0xFFE5674F));
    case 'f_tepegoz': // tek gözlü dev
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: o + const Offset(0, 4), width: 52 * k, height: 54 * k), const Radius.circular(22)), fill(const Color(0xFF7D6B55)));
      c.drawCircle(o + const Offset(0, -6), 12 * k, fill(Colors.white));
      c.drawCircle(o + const Offset(0, -6), 6 * k, fill(const Color(0xFF8A1C1C)));
      c.drawCircle(o + const Offset(0, -6), 2.5 * k, fill(Colors.black));
      c.drawLine(o + Offset(-12 * k, 14 * k), o + Offset(12 * k, 14 * k), stroke(DkColors.ink, 2.5));
    case 'f_sahmaran': // taçlı yılan kraliçe
      final body = Path()..moveTo(o.dx - 30, o.dy + 26);
      for (var t = 0; t <= 6; t++) {
        body.quadraticBezierTo(o.dx - 30 + t * 10 + 5, o.dy + 26 + (t.isEven ? -10 : 10), o.dx - 30 + (t + 1) * 10, o.dy + 22 - t * 6.0);
      }
      c.drawPath(body, stroke(const Color(0xFF3F8C5A), 9));
      c.drawCircle(o + const Offset(14, -14), 12 * k, fill(const Color(0xFFE2C9A6)));
      c.drawPath(Path()..moveTo(o.dx + 2, o.dy - 26)..lineTo(o.dx + 6, o.dy - 36)..lineTo(o.dx + 14, o.dy - 30)..lineTo(o.dx + 22, o.dy - 36)..lineTo(o.dx + 26, o.dy - 26)..close(), fill(DkColors.gold));
      c.drawCircle(o + const Offset(10, -14), 1.8, fill(const Color(0xFF1E5A3A)));
      c.drawCircle(o + const Offset(18, -14), 1.8, fill(const Color(0xFF1E5A3A)));
    default: // Erlik: boynuzlu taht sahibi
      c.drawPath(Path()..moveTo(o.dx - 28 * k, o.dy + 30)..lineTo(o.dx - 18, o.dy - 14)..lineTo(o.dx + 18, o.dy - 14)..lineTo(o.dx + 28 * k, o.dy + 30)..close(), fill(const Color(0xFF231C2E)));
      c.drawCircle(o + const Offset(0, -18), 12 * k, fill(const Color(0xFF3A2E4A)));
      for (final sx in const [-1.0, 1.0]) {
        c.drawPath(Path()..moveTo(o.dx + sx * 8, o.dy - 26)..quadraticBezierTo(o.dx + sx * 30, o.dy - 30, o.dx + sx * 28, o.dy - 46)..lineTo(o.dx + sx * 14, o.dy - 28)..close(), fill(const Color(0xFF8A1C1C)));
      }
      eyes(o + const Offset(0, -19), const Color(0xFFFF6A3D));
      for (var i = 0; i < 5; i++) {
        c.drawCircle(o + Offset(-16.0 + i * 8, 12), 2, fill(DkColors.gold));
      }
  }
}

/// Destan kartı: keçe yüzlü, üstte kilim şeridi, sol üstte enerji bedeli.
class DkCardView extends StatelessWidget {
  final String id;
  final String lang;
  final bool playable, highlight, small;
  final int str;
  final VoidCallback onTap;
  const DkCardView({super.key, required this.id, required this.lang, required this.playable, required this.highlight, required this.str, required this.onTap, this.small = false});

  @override
  Widget build(BuildContext context) {
    final k = dkCard(id);
    final up = dkUp(id);
    final effects = <Widget>[
      if (k.dmg > 0) IconNum(Icons.local_fire_department, '${k.dmg + str}${k.hits > 1 ? '×${k.hits}' : ''}', color: SColors.bad),
      if (k.blkDmg) const IconNum(Icons.local_fire_department, '=', color: SColors.bad),
      if (k.blkDmg) const IconNum(Icons.shield, '', color: SColors.accent),
      if (k.blk > 0) IconNum(Icons.shield, '${k.blk}', color: SColors.accent),
      if (k.draw > 0) IconNum(Icons.style, '+${k.draw}'),
      if (k.energy > 0) IconNum(Icons.bolt, '+${k.energy}', color: const Color(0xFF9A6A10)),
      if (k.heal > 0) IconNum(Icons.favorite, '+${k.heal}', color: const Color(0xFF2F6B45)),
      if (k.str > 0) IconNum(Icons.fitness_center, '+${k.str}', color: const Color(0xFF2F6B45)),
      if (k.weak > 0) IconNum(Icons.trending_down, '${k.weak}', color: const Color(0xFF2F6B45)),
      if (k.poison > 0) IconNum(Icons.coronavirus, '${k.poison}', color: const Color(0xFF3F7A3A)),
      if (k.thorns > 0) IconNum(Icons.grass, '${k.thorns}', color: const Color(0xFF2F6B45)),
      if (k.pierce) const Icon(Icons.arrow_forward, size: 16, color: DkColors.ink),
      if (k.exhaust) const Icon(Icons.hourglass_bottom, size: 14, color: Colors.black45),
    ];
    final curse = dkBase(id) == 'karasis';
    final face = curse ? const Color(0xFF9C9AA8) : (k.attacks ? DkColors.felt : const Color(0xFFE3EEE6));
    final w = small ? 78.0 : 92.0, h = small ? 102.0 : 122.0;
    final name = '${st(lang, 'dkc_${dkBase(id)}')}${up ? '+' : ''}';
    return Semantics(
      button: true,
      label: up ? '$name, ${st(lang, 'dk_forged')}' : name,
      child: GestureDetector(
        onTap: onTap,
        child: Opacity(
          opacity: playable ? 1 : 0.5,
          child: Container(
            width: w,
            height: h,
            decoration: BoxDecoration(
              color: face,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: highlight ? Colors.white : (up ? DkColors.gold : const Color(0x55000000)), width: highlight || up ? 3 : 1),
              boxShadow: const [BoxShadow(blurRadius: 4, color: Colors.black38, offset: Offset(0, 2))],
            ),
            child: DefaultTextStyle.merge(
              style: const TextStyle(color: DkColors.ink),
              child: Column(children: [
                SizedBox(height: 10, width: double.infinity, child: CustomPaint(painter: _KilimStrip(curse ? const Color(0xFF55536A) : (k.attacks ? DkColors.wool : DkColors.turq)))),
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 2, 4, 0),
                  child: Row(children: [
                    Container(
                      width: 22,
                      height: 22,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(color: DkColors.gold, shape: BoxShape.circle),
                      child: FittedBox(fit: BoxFit.scaleDown, child: Text('${k.cost}', style: const TextStyle(fontWeight: FontWeight.w900, color: DkColors.ink))),
                    ),
                  ]),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    // Büyük yazıda ad kesilmez: kart genişliğinde en çok üç satır, sığmazsa küçülür.
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: SizedBox(
                        width: w - 8,
                        child: Text(name, textAlign: TextAlign.center, maxLines: 3, style: TextStyle(fontSize: small ? 11 : 12, fontWeight: FontWeight.w800, color: DkColors.ink)),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Wrap(alignment: WrapAlignment.center, spacing: 4, runSpacing: 2, children: effects),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _KilimStrip extends CustomPainter {
  final Color c;
  const _KilimStrip(this.c);
  @override
  void paint(Canvas canvas, Size s) {
    canvas.drawRRect(RRect.fromRectAndCorners(Offset.zero & s, topLeft: const Radius.circular(9), topRight: const Radius.circular(9)), fill(c));
    final n = (s.width / 10).floor();
    for (var i = 0; i < n; i++) {
      final x = i * s.width / n;
      canvas.drawPath(
          Path()
            ..moveTo(x, s.height)
            ..lineTo(x + s.width / n / 2, 2)
            ..lineTo(x + s.width / n, s.height)
            ..close(),
          fill(i.isEven ? DkColors.gold : DkColors.felt));
    }
  }

  @override
  bool shouldRepaint(covariant _KilimStrip old) => old.c != c;
}
