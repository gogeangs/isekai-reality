import 'dart:math' as math;

import 'element_rules.dart';
import 'equipment_rules.dart' show EquipGrade;
import 'monsters.dart';
import 'stat_rules.dart';

/// 묶음 99 #513: 장비 추가 능력 하나
class ExtraInfo {
  const ExtraInfo(this.key, this.label, this.group, this.lo, this.hi, {this.unit = '%', this.rare = false});

  /// 저장 열쇠 (장비 extras)
  final String key;

  /// 짧은 이름 (「치명 +6%」)
  final String label;

  /// 'battle' · 'guard' · 'life' · 'stat' · 'rare'
  final String group;

  /// 1막 흰 기준 범위 (막 · 등급만큼 커짐)
  final int lo;
  final int hi;
  final String unit;
  final bool rare;
}

/// 묶음 99 #513: 장비 추가 능력 — 전투 · 방어 · 생활 · 지금 5능력 · 희귀 (보라 · 주황에만 가끔)
abstract final class ExtraRules {
  // 전투
  static const atk = 'atkP', crit = 'critP', critDmg = 'critD', steal = 'steal', elem = 'elemP', first = 'first';
  // 방어
  static const def = 'defP', hp = 'hpP', resElem = 'resE', resStatus = 'resS', evade = 'evadeP';
  // 생활
  static const exp = 'expP', gold = 'goldP', drop = 'dropP', walk = 'walkP', wear = 'wearL', harvest = 'harvestP';
  // 희귀
  static const killHeal = 'rKill', twice = 'rTwice', shield = 'rShield', mpStart = 'rMp';

  static const List<ExtraInfo> all = [
    ExtraInfo(atk, '공격', 'battle', 2, 4),
    ExtraInfo(crit, '치명', 'battle', 1, 3),
    ExtraInfo(critDmg, '치명 피해', 'battle', 4, 8),
    ExtraInfo(steal, '흡혈', 'battle', 1, 2),
    ExtraInfo(elem, '속성 피해', 'battle', 3, 6),
    ExtraInfo(first, '선공', 'battle', 3, 6),
    ExtraInfo(def, '방어', 'guard', 1, 3),
    ExtraInfo(hp, '최대 HP', 'guard', 2, 4),
    ExtraInfo(resElem, '속성 저항', 'guard', 3, 6),
    ExtraInfo(resStatus, '상태 저항', 'guard', 5, 10),
    ExtraInfo(evade, '피하기', 'guard', 1, 2),
    ExtraInfo(exp, '경험치', 'life', 2, 4),
    ExtraInfo(gold, '금화', 'life', 3, 6),
    ExtraInfo(drop, '물건 나옴', 'life', 2, 4),
    ExtraInfo(walk, '걸음 보상', 'life', 3, 6),
    ExtraInfo(wear, '덜 닳음', 'life', 5, 10),
    ExtraInfo(harvest, '채집', 'life', 3, 6),
    ExtraInfo(killHeal, '쓰러뜨리면 HP', 'rare', 2, 4, rare: true),
    ExtraInfo(twice, '가끔 두 번 때림', 'rare', 4, 8, rare: true),
    ExtraInfo(shield, '첫 피해 막기', 'rare', 1, 1, unit: '', rare: true),
    ExtraInfo(mpStart, '시작 MP', 'rare', 5, 10, unit: '', rare: true),
  ];

  static final Map<String, ExtraInfo> _byKey = {for (final e in all) e.key: e};
  static ExtraInfo? info(String key) => _byKey[key];
  static bool isRare(String key) => _byKey[key]?.rare ?? false;

  /// 지금 5능력 (힘 · 민첩 · 지능 · 체력 · 행운, 1막 +1~3)
  static final List<String> statKeys = [for (final k in StatKind.values) k.name];

  /// 보통 능력 (희귀 빼고) + 5능력
  static final List<String> rollable = [
    for (final e in all)
      if (!e.rare) e.key,
    ...statKeys,
  ];
  static final List<String> rares = [for (final e in all) if (e.rare) e.key];

  /// 막(1~5)마다 커지는 배율 · 등급마다
  static double actScale(int act) => 1 + 0.35 * (act.clamp(1, 5) - 1);
  static double gradeScale(EquipGrade g) => switch (g) {
        EquipGrade.white => 1.0,
        EquipGrade.green => 1.0,
        EquipGrade.blue => 1.15,
        EquipGrade.purple => 1.3,
        EquipGrade.orange => 1.5,
      };

  /// 등급별 개수: 초록 1 · 파랑 1~2 · 보라 2 · 주황 3 (+ 보라 25% · 주황 40% 희귀 하나)
  static (int, double) countOf(EquipGrade g, math.Random rng) => switch (g) {
        EquipGrade.white => (0, 0),
        EquipGrade.green => (1, 0),
        EquipGrade.blue => (1 + rng.nextInt(2), 0),
        EquipGrade.purple => (2, 0.25),
        EquipGrade.orange => (3, 0.40),
      };

  /// 한 능력의 막 · 등급 범위
  static (int, int) rangeOf(String key, int act, EquipGrade g) {
    final s = actScale(act) * gradeScale(g);
    final e = _byKey[key];
    if (e == null) {
      // 5능력: 1막 1~3, 막마다 커짐
      return ((1 * s).round().clamp(1, 99), (3 * s).round().clamp(1, 99));
    }
    if (e.key == shield) return (1, 1);
    return ((e.lo * s).round().clamp(1, 999), (e.hi * s).round().clamp(1, 999));
  }

  /// 추가 능력 굴리기. [monster] 가 있으면 그 몬스터가 잘 주는 능력이 더 자주 (4배)
  static Map<String, int> roll(EquipGrade g, math.Random rng, {int act = 1, MonsterId? monster}) {
    final (count, rareChance) = countOf(g, rng);
    final fav = monster == null ? const <String>[] : favoredOf(monster);
    final pool = [
      for (final k in rollable) ...List.filled(fav.contains(k) ? 4 : 1, k),
    ];
    final out = <String, int>{};
    for (var i = 0; i < count; i++) {
      final k = pool[rng.nextInt(pool.length)];
      final (lo, hi) = rangeOf(k, act, g);
      out[k] = (out[k] ?? 0) + lo + rng.nextInt(hi - lo + 1);
    }
    if (rareChance > 0 && rng.nextDouble() < rareChance) {
      final k = rares[rng.nextInt(rares.length)];
      final (lo, hi) = rangeOf(k, act, g);
      out[k] = lo + rng.nextInt(hi - lo + 1);
    }
    return out;
  }

  /// 짧은 줄 (「치명 +6%」 · 「힘 +3」 · 「첫 피해 막기」)
  static String label(String key, int v) {
    final e = _byKey[key];
    if (e == null) return '${StatKindInfo.parse(key)?.label ?? key} +$v';
    if (e.key == shield) return e.label;
    return '${e.label} +$v${e.unit}';
  }

  // ───────────── 몬스터마다 잘 나오는 능력 2~3개

  static List<String> favoredOf(MonsterId m) {
    final n = m.name.toLowerCase();
    bool has(List<String> w) => w.any(n.contains);
    if (has(['wolf', 'hound', 'werewolf', 'beast'])) return const [crit, critDmg, first];
    if (has(['golem', 'armor', 'colossus', 'warden', 'stone', 'tortoise', 'gargoyle', 'knight', 'guard'])) {
      return const [def, hp, resStatus];
    }
    if (has(['bat', 'vampire', 'wraith', 'ghoul', 'banshee', 'death', 'dullahan', 'lich'])) return const [steal, critDmg];
    if (has(['slime', 'jelly'])) {
      return Monsters.info(m).element == null ? const [hp, resStatus] : const [elem, resElem, hp];
    }
    if (has(['rat', 'goblin', 'kobold', 'cart', 'orc', 'merc'])) return const [gold, drop, atk];
    if (has(['harpy', 'griffin', 'roc', 'butterfly', 'owl', 'phoenix', 'centaur', 'elf', 'archer'])) {
      return const [first, evade, crit];
    }
    if (has(['treant', 'dryad', 'spider', 'arachne', 'kelpie', 'naga', 'grove'])) return const [harvest, hp, resStatus];
    if (has(['rabbit', 'boar', 'troll', 'ogre', 'bear', 'lizard'])) return const [atk, hp, walk];
    if (has(['dragon', 'drake', 'ifrit', 'salamander', 'hydra', 'wyvern', 'kraken', 'basilisk', 'sphinx'])) {
      return const [elem, resElem, critDmg];
    }
    if (has(['ash', 'cult', 'priest', 'zealot', 'clone', 'doppel', 'black'])) return const [exp, atk, resElem];
    return Monsters.info(m).element != null ? const [elem, resElem] : const [atk, def, exp];
  }

  /// 도감 한 줄 「잘 나오는 능력 · 치명 · 치명 피해 · 선공」
  static String favoredLine(MonsterId m) => [for (final k in favoredOf(m)) _byKey[k]?.label ?? k].join(' · ');

  /// 장비 능력 합 (입은 장비 모두, 망가진 장비는 절반)
  static Map<String, int> sum(Iterable<({Map<String, int> extras, bool half})> items) {
    final out = <String, int>{};
    for (final it in items) {
      it.extras.forEach((k, v) {
        if (StatKindInfo.parse(k) != null) return;
        out[k] = (out[k] ?? 0) + (it.half ? v ~/ 2 : v);
      });
    }
    return out;
  }

  /// 합에서 비율 (퍼센트 → 0.xx)
  static double ratio(Map<String, int> ex, String key) => (ex[key] ?? 0) / 100;

  /// 속성 저항: 모든 속성에 똑같이
  static Map<Element, double> elemResist(Map<String, int> ex) {
    final r = ratio(ex, resElem);
    if (r <= 0) return const {};
    return {for (final e in Element.values) e: r};
  }
}
