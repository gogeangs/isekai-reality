import 'dart:math' as math;

import 'bag_rules.dart';
import 'deliver_rules.dart';
import 'field_monster_rules.dart';
import 'harvest_rules.dart';
import 'materials.dart';
import 'monsters.dart';

/// 상인이 가끔 들고 오는 특별한 물건 (떠돌이 상인 부록 3장)
enum MerchantSpecial {
  gem('보석', 300, 25),
  note('레시피 쪽지', 150, 20),
  whetstone('도르군의 숫돌', 600, 15),
  egg('알', 500, 12),
  ticket('모집권', 500, 10),
  shard('희귀 스킬북 조각', 800, 10),
  evoStone('진화의 돌', 2000, 5),
  rareEgg('희귀한 알', 1500, 3);

  const MerchantSpecial(this.label, this.price, this.weight);
  final String label;
  final int price;
  final int weight;
}

/// 떠돌이 상인 (규칙서 부록 — 떠돌이 상인 · 묶음 115)
abstract final class MerchantRules {
  /// 새로 3,000보마다 30%, 하루 1번, 30분 머묾
  static const int steps = 3000;
  static const double chance = 0.30;
  static const int perDay = 1;
  static const Duration stay = Duration(minutes: 30);

  /// 내 자리에서 150~400m 에 선다 · 80m 안이면 바로 산다 (채집 자리에 닿는 거리)
  static const double spotMinM = 150, spotMaxM = 400;
  static double get reachM => HarvestRules.reachM;

  /// 30% 로 네 번째 칸에 특별한 물건
  static const double specialChance = 0.30;

  /// 재료의 단계 → 금화
  static int tierPrice(int tier) => const [60, 90, 130, 180, 240][(tier - 1).clamp(0, 4)];

  /// 값: 단계 값 (그 재료를 잡화상에 파는 기본 값의 3배보다 작으면 3배 값)
  static int priceOf(MaterialId m, int tier) => math.max(tierPrice(tier), BagRules.materialPrice(m) * 3);

  /// 채집 귀한 재료 (열린 채집 자리의 것만 · 단계는 내 단계)
  static const Map<HarvestKind, MaterialId> harvestRares = {
    HarvestKind.herb: MaterialId.dewHerb,
    HarvestKind.ore: MaterialId.manaOre,
    HarvestKind.wood: MaterialId.sturdyKnot,
    HarvestKind.water: MaterialId.riverPearl,
  };

  /// 몬스터가 처음 나오는 단계 (1단계 몬스터 · 2~5단계 · 밤)
  static int monsterTier(MonsterId m) {
    if (DeliverRules.tierOne.contains(m)) return 1;
    for (var t = 2; t <= 5; t++) {
      if (DeliverRules.monstersUpTo(t).contains(m)) return t;
    }
    return 5;
  }

  /// 후보 재료 → 그 재료의 단계 (여러 단계에서 나오면 내 단계 이하에서 가장 높은 단계)
  static Map<MaterialId, int> candidates({required int level, required Set<HarvestKind> openKinds}) {
    final tier = FieldMonsterRules.tierOf(level);
    final out = <MaterialId, int>{};
    void put(MaterialId m, int t) {
      if (DeliverRules.excluded(m)) return;
      out[m] = math.max(out[m] ?? 0, t);
    }

    for (final m in DeliverRules.monstersUpTo(tier)) {
      final t = monsterTier(m);
      put(LootRules.dropsOf(m).rare, t);
      // 묶음 115 전리품 재료 (그 몬스터가 내 단계 이하일 때)
      if (LootRules.trophyOf(m) case final tr?) out[tr] = math.max(out[tr] ?? 0, t);
    }
    for (final e in harvestRares.entries) {
      if (openKinds.contains(e.key)) put(e.value, tier);
    }
    return out;
  }

  /// 귀한 재료 세 가지 (서로 다르게 · 적어도 하나는 내 지금 단계의 재료) → 금화
  static Map<MaterialId, int> offers(math.Random rng, {required int level, required Set<HarvestKind> openKinds}) {
    final tier = FieldMonsterRules.tierOf(level);
    final c = candidates(level: level, openKinds: openKinds);
    final now = [for (final e in c.entries) if (e.value == tier) e.key]..shuffle(rng);
    final rest = [for (final e in c.entries) if (e.value != tier) e.key]..shuffle(rng);
    final picked = <MaterialId>[];
    if (now.isNotEmpty) picked.add(now.removeAt(0));
    final pool = [...now, ...rest]..shuffle(rng);
    for (final m in pool) {
      if (picked.length >= 3) break;
      picked.add(m);
    }
    return {for (final m in picked) m: priceOf(m, c[m]!)};
  }

  /// 조건이 맞는 것 가운데 몫으로 하나
  static MerchantSpecial? pickSpecial(math.Random rng, Set<MerchantSpecial> allowed) {
    final list = [for (final s in MerchantSpecial.values) if (allowed.contains(s)) s];
    if (list.isEmpty) return null;
    final total = list.fold<int>(0, (t, s) => t + s.weight);
    var r = rng.nextInt(total);
    for (final s in list) {
      r -= s.weight;
      if (r < 0) return s;
    }
    return list.last;
  }

  // ───────────── 저장 키 (상인이 파는 것: 재료 이름 · 특별한 물건은 'sp:종류[:재료]')

  static const String specialPrefix = 'sp:';
  static String specialKey(MerchantSpecial s, [MaterialId? m]) =>
      '$specialPrefix${s.name}${m == null ? '' : ':${m.name}'}';
  static bool isSpecial(String key) => key.startsWith(specialPrefix);
  static MerchantSpecial? specialOf(String key) {
    if (!isSpecial(key)) return null;
    final parts = key.substring(specialPrefix.length).split(':');
    return MerchantSpecial.values.asNameMap()[parts.first];
  }

  /// 보석 · 책 조각의 재료
  static MaterialId? specialMat(String key) {
    if (!isSpecial(key)) return Materials.byName(key);
    final parts = key.substring(specialPrefix.length).split(':');
    return parts.length > 1 ? Materials.byName(parts[1]) : null;
  }

  // ───────────── 상인의 부탁 (5-1장): 납품 의뢰와 같은 규칙 · 같은 보상

  /// 부탁 재료: 납품 의뢰 후보에서 (그 만남에 상인이 파는 재료는 빼고)
  static MaterialId? pickRequest(int h, ({List<MaterialId> common, List<MaterialId> rare}) pool, Set<MaterialId> selling) =>
      DeliverRules.pick(h, (
        common: [for (final m in pool.common) if (!selling.contains(m)) m],
        rare: [for (final m in pool.rare) if (!selling.contains(m)) m],
      ));
}
