import 'package:flutter_test/flutter_test.dart';
import 'package:studio_core/core/level_plan.dart';
import 'package:strateji_motoru/src/games/destan.dart';
import 'package:strateji_motoru/src/games/destan_logic.dart';
import 'package:strateji_motoru/src/games/destan_texts.dart';
import 'package:strateji_motoru/strateji_motoru.dart';

void main() {
  test('Destan: bot 1, 2, 3, 5, 10, 500 ve 50.000. bölümleri sonuna kadar oynar', () {
    final rules = stratejiRulesFor('oyun-destan-kartlari', 'destan');
    expect(rules.levelCount, 100000);
    final planner = LevelPlanner(gameId: rules.gameId, optionalMechanics: const []);
    for (final n in const [1, 2, 3, 5, 10, 500, 50000]) {
      final gl = rules.build(planner.spec(n));
      expect(gl.validation.ok, isTrue, reason: 'bölüm $n');
      final z = gl.puzzle.puzzle as DestanPuzzle;
      final s = DkSim(z.seed, z.d);
      expect(s.botRun(), isTrue, reason: 'bölüm $n');
      expect(s.phase, 6);
      expect(s.floor, s.map.length - 1, reason: 'bekçiye varılır');
      expect(s.here!.type, DkNode.boss);
    }
  });

  test('Harita: her düğüme yol var, son kat tek bekçi, ocak katı bekçiden önce', () {
    for (var seed = 1; seed < 300; seed++) {
      for (final d in const [1, 5, 10]) {
        final m = dkMap(seed, d);
        expect(m.length, 6 + d ~/ 2);
        expect(m.last.single.type, DkNode.boss);
        expect(m[m.length - 2].every((n) => n.type == DkNode.rest), isTrue);
        for (var f = 1; f < m.length; f++) {
          for (final n in m[f]) {
            expect(m[f - 1].any((a) => a.next.contains(n.index)), isTrue, reason: '$seed $d $f');
          }
        }
        for (final row in m) {
          for (final n in row) {
            if (n.type == DkNode.elite || n.type == DkNode.treasure) expect(n.relic, isNotNull);
          }
        }
        if (d >= 7) expect(m.last.single.foe!.key, 'f_erlik');
      }
    }
  });

  test('Kurallar: dövülmüş kart güçlenir, zehir azalarak işler, ozan yalnız temel kartı çıkarır', () {
    expect(dkCard('ok+').dmg, dkCard('ok').dmg + 3);
    expect(dkCard('od+').dmg, dkCard('od').dmg + 1);
    expect(dkCard('simsek+').cost, 2);
    expect(dkCard('yilanotu+').poison, 7);
    final s = DkSim(42, 3);
    s.go(s.choices.first);
    expect(s.phase, 1);
    s.epoison = 3;
    final e = s.ehp;
    s.endTurn();
    if (s.phase == 1) {
      expect(s.ehp, lessThanOrEqualTo(e - 3));
      expect(s.epoison, 2);
    }
    final t = DkSim(7, 2)..phase = 4;
    final i = t.deck.indexOf('basat');
    expect(t.canRemove(i), isFalse);
    final n = t.deck.length;
    t.ozan(t.deck.indexOf('kalkan'));
    expect(t.deck.length, n - 1);
    final u = DkSim(9, 2)..phase = 3;
    u.upgrade(0);
    expect(u.deck[0], 'kilic+');
    expect(u.canUpgrade(0), isFalse);
  });

  test('Kahramanlar dengeli: her kahraman bot ile seferlerin çoğunu bitirir', () {
    for (var h = 0; h < kDkHeroes.length; h++) {
      var w = 0;
      for (var seed = 0; seed < 40; seed++) {
        if (DkSim(seed * 31 + 5, 4, heroIndex: h).botRun()) w++;
      }
      expect(w, greaterThan(30), reason: kDkHeroes[h].key);
    }
  });

  test('Metinler 33 dilde, her kart, düşman, kahraman ve tılsımın adı var', () {
    for (final e in kDestanTexts.entries) {
      expect(e.value.length, 33, reason: e.key);
    }
    for (final id in kDkCards.keys) {
      expect(kDestanTexts.containsKey('dkc_$id'), isTrue, reason: id);
    }
    for (final f in [...kDkFoes, ...kDkElites, ...kDkBosses]) {
      expect(kDestanTexts.containsKey(f.key), isTrue, reason: f.key);
    }
    for (final h in kDkHeroes) {
      expect(kDestanTexts.containsKey(h.key), isTrue);
    }
    for (final r in kDkRelics) {
      expect(kDestanTexts.containsKey('r_$r'), isTrue, reason: r);
    }
    expect(st('ar', 'f_tepegoz'), isNot('f_tepegoz'));
  });
}
