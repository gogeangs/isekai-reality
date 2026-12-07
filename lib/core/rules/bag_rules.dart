import 'dart:math' as math;

import '../models/armory.dart';
import 'equipment_rules.dart';
import 'job_rules.dart';
import 'materials.dart';
import 'potion_price_rules.dart';
import 'town_rules.dart';

/// 가방 칸 . 마석·금화는 칸을 차지하지 않는다.
/// 같은 아이템은 한 칸에 99개까지, 장비는 한 칸에 하나.
class BagRules {
  BagRules._();

  static const int baseSlots = 20;
  static const int slotsPerExpansion = 5;
  static const int maxSlots = 100;
  static const int stackMax = 99;

  /// 한 칸씩 열기: [opened] 칸 연 뒤 다음 한 칸 가격.
  /// 80 → 100 → 130 → 170 → 220 → 280 … (오름폭이 10씩 커진다)
  /// 상한 없이 같은 식으로 계속 (최대 칸 수는 그대로)
  static int slotCost(int opened) => 80 + 5 * opened * opened + 15 * opened;

  /// 광고로도 열 수 있는 칸 (한 칸씩 연 것 중 첫째·둘째)
  static const int adSlots = 2;

  /// 칸 수 (예전 5칸 묶음 + 한 칸씩 연 칸 + 다른 방법으로 늘린 칸)
  static int capacity(
          {int goldExpansions = 0, int extraSlots = 0, int singleSlots = 0}) =>
      math.min(
          maxSlots,
          baseSlots +
              goldExpansions * slotsPerExpansion +
              extraSlots +
              singleSlots);

  static int stacks(int n) => n <= 0 ? 0 : (n + stackMax - 1) ~/ stackMax;

  /// 쓰는 칸 수: 재료·소비 아이템은 99개마다 한 칸, 입지 않은 장비·펫 알은 하나씩
  static int usedSlots({
    required Map<MaterialId, int> materials,
    required Map<ShopItem, int> items,
    required Armory armory,
    int eggs = 0,
    List<int> extraStacks = const [],
  }) {
    var n = eggs;
    for (final v in extraStacks) {
      n += stacks(v);
    }
    for (final v in materials.values) {
      n += stacks(v);
    }
    for (final v in items.values) {
      n += stacks(v);
    }
    for (final e in armory.items) {
      if (!armory.isWorn(e)) n++;
    }
    return n;
  }

  // ───────────────────────── 판매 가격 (잡화상에서 팔 때, 가방이 가득 차 금화로 바뀔 때)

  /// 잡화상에 팔 수 있는 재료인지 (희귀 책 조각은 사고팔 수 없음)
  static bool sellable(MaterialId m) => !JobRules.isShard(m);

  /// 버릴 수 있는지 (희귀 스킬북은 버리지 않음)
  static bool discardable(MaterialId m) => !JobRules.isRareBookItem(m);

  static int materialPrice(MaterialId m) =>
      Materials.info(m).price ?? (Materials.info(m).rare ? 25 : 5);

  /// 물약은 만든 재료 값보다 조금 더 (산 값보다는 낮게)
  static int itemPrice(ShopItem i) => PotionPriceRules.itemSell(i);

  /// 등급 값 × (1 + 0.1 × 강화) × 기본 능력 배수(#551: 첫 장비 1배 ~ 가장 센 장비 3배).
  /// 만드는 값(만들 때 금화 + 재료를 잡화상에 판 값)을 넘지 않게 자름 — 다만 예전 값(배수 1)보다 낮아지지는 않음
  static int equipPrice(EquipItem e) {
    final old = (gradeBase(e.grade) * (1 + 0.1 * e.enhance)).round();
    final raw = (old * powerMult(e.base)).round();
    if (raw <= old) return old;
    final make = craftValue(e.base);
    if (make == null) return raw;
    return math.max(old, math.min(raw, make - 1));
  }

  static int gradeBase(EquipGrade g) => switch (g) {
        EquipGrade.white => 30,
        EquipGrade.green => 60,
        EquipGrade.blue => 120,
        EquipGrade.purple => 250,
        EquipGrade.orange => 500,
      };

  /// 기본 능력 세기 (흰색 +0): 공격 + 받는 피해 + 최대 HP + 치명 + 회피 (비율 합)
  static double basePower(EquipBaseInfo i) => i.attack + i.reduce + i.maxHp + math.max(0, i.crit) + i.evade;

  /// 부위마다 가장 약한 장비 1배 → 가장 센 장비 3배 (같은 단계면 부위가 달라도 비슷하게)
  static double powerMult(EquipBase b) {
    final info = EquipmentRules.info(b);
    final (lo, hi) = _slotRange[info.slot] ?? (0.0, 0.0);
    if (hi <= lo) return 1;
    return 1 + 2 * ((basePower(info) - lo) / (hi - lo)).clamp(0.0, 1.0);
  }

  static final Map<EquipSlot, (double, double)> _slotRange = () {
    final m = <EquipSlot, (double, double)>{};
    for (final i in EquipmentRules.allInfos) {
      final p = basePower(i);
      if (p <= 0) continue;
      final (lo, hi) = m[i.slot] ?? (p, p);
      m[i.slot] = (math.min(lo, p), math.max(hi, p));
    }
    return m;
  }();

  /// 만드는 값: 만들 때 금화 + 재료를 잡화상에 판 값 (만들 수 없는 장비는 null)
  static int? craftValue(EquipBase b) {
    final i = EquipmentRules.info(b);
    if (i.recipe.isEmpty) return null;
    var v = i.gold;
    i.recipe.forEach((m, n) => v += materialPrice(m) * n);
    return v;
  }

  /// 새로 얻은 재료가 가방에 들어갈 만큼만 넣고, 나머지는 금화로 바꾼다.
  /// 이미 있는 칸에 쌓이는 것은 칸을 더 쓰지 않는다.
  static ({Map<MaterialId, int> kept, int gold}) fit({
    required Map<MaterialId, int> incoming,
    required Map<MaterialId, int> have,
    required int freeSlots,
  }) {
    final kept = <MaterialId, int>{};
    var gold = 0;
    var free = freeSlots;
    for (final e in incoming.entries) {
      final cur = have[e.key] ?? 0;
      final room = cur == 0 ? 0 : stacks(cur) * stackMax - cur;
      var take = math.min(room, e.value);
      var rest = e.value - take;
      while (rest > 0 && free > 0) {
        final n = math.min(stackMax, rest);
        take += n;
        rest -= n;
        free--;
      }
      if (take > 0) kept[e.key] = take;
      gold += rest * materialPrice(e.key);
    }
    return (kept: kept, gold: gold);
  }
}
