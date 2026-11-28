// Strateji düelloları: yapay zekâ yalnız kurallı hamle yapar, maç her zaman
// biter, aynı yapay zekâ iki koltukta oynayınca bir taraf (ilk başlayan)
// ezici biçimde kayırılmaz (QA turu).
import 'package:flutter_test/flutter_test.dart';
import 'package:strateji_motoru/strateji_motoru.dart';

void main() {
  final Map<String, DuelGame Function(int seed)> kinds = {
    'altigen': HDuel.new,
    'taktik': TDuel.new,
    'heybe': HbDuel.new,
  };
  for (final e in kinds.entries) {
    test('${e.key}: 40 tohumda bot×bot — kurallı hamle, maç biter, taraf dengesi', () {
      final wins = [0, 0, 0]; // koltuk 0, koltuk 1, berabere
      var moves = 0;
      for (var seed = 1; seed <= 40; seed++) {
        final g = e.value(seed * 7919);
        var n = 0;
        while (!g.over && n < 5000) {
          final s = g.turnSeat;
          final mv = g.botMove();
          final ap = g.applied;
          expect(g.apply(s, mv), isTrue, reason: '${e.key} tohum $seed hamle $n: $mv');
          // Sırası olmayan koltuğun hamlesi reddedilir, durum değişmez.
          if (!g.over && g.turnSeat != s) {
            final h2 = g.hash;
            expect(g.apply(1 - g.turnSeat, mv), isFalse);
            expect(g.hash, h2);
          }
          expect(g.applied, ap + 1, reason: 'uygulanan hamle sayılmalı');
          n++;
        }
        expect(g.over, isTrue, reason: '${e.key} tohum $seed $n hamlede bitmedi');
        wins[g.winner < 0 ? 2 : g.winner]++;
        moves += n;
      }
      // ignore: avoid_print
      print('${e.key} bot×bot: koltuk0 ${wins[0]}, koltuk1 ${wins[1]}, berabere ${wins[2]}, ort. ${moves / 40} hamle');
      expect(wins[0], lessThanOrEqualTo(28), reason: 'ilk koltuk ezici kayırılıyor');
      expect(wins[1], lessThanOrEqualTo(28), reason: 'ikinci koltuk ezici kayırılıyor');
    });
  }
}
