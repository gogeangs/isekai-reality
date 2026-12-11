import 'dart:math' as math;

import '../models/armory.dart';
import 'boss_gear_rules.dart';
import 'element_rules.dart';
import 'equipment_rules.dart';
import 'extra_rules.dart';
import 'materials.dart';
import 'mon_gear_rules.dart';
import 'monsters.dart';
import 'tier_gear_rules.dart';

/// #590 장비 세공 — 추가 능력 줄을 다시 뽑는다 (초록 등급부터, 실패 없음, 되돌릴 수 없음)
abstract final class RefineRules {
  /// 보석 2개 (열 가지 어느 것이든, 섞어도 됨)
  static const int gems = 2;

  /// 등급마다 금화
  static int gold(EquipGrade g) => switch (g) {
        EquipGrade.white => 0,
        EquipGrade.green => 400,
        EquipGrade.blue => 1000,
        EquipGrade.purple => 2400,
        EquipGrade.orange => 6000,
      };

  /// 주황은 별철 조각 1개 더
  static int starIron(EquipGrade g) => g == EquipGrade.orange ? 1 : 0;

  /// 한 줄 잠그기: 금 광석 1개 더
  static const int lockGoldOre = 1;

  /// 대장일 숙련도 (강화와 같음)
  static const int mastery = 2;

  /// 세공할 수 있는 장비 (추가 능력이 있는 초록 등급부터)
  static bool canRefine(EquipItem it) => it.grade != EquipGrade.white && it.extras.isNotEmpty;

  /// 잠글 수 있는지 (줄이 둘 이상)
  static bool canLock(EquipItem it) => it.extras.length > 1;

  /// 보석 열 가지
  static final List<MaterialId> gemList = [for (final e in Element.values) Materials.elementGem(e)];

  /// 보스 세트 (예전 5능력 표로 굴린 장비)
  static bool legacy(EquipItem it) => BossGearRules.setOf(it.base) != null;

  /// 추가 능력을 굴린 막 — 저장된 값, 없으면 단계 장비의 막, 그것도 없으면 [fallback] (지금 막)
  static int actOf(EquipItem it, int fallback) =>
      it.extraAct > 0 ? it.extraAct : (TierGearRules.tierOf(it.base)?.act ?? fallback.clamp(1, 5));

  /// 그 몬스터가 잘 주는 능력 (몬스터 장비 · 3막 몬스터가 떨어뜨린 장비)
  static MonsterId? monsterOf(EquipItem it) =>
      (it.extraMon == null ? null : Monsters.byName(it.extraMon!)) ?? MonGearRules.monsterOf(it.base);

  /// 다시 굴리기. 줄 수 · 희귀 줄 수는 그대로, [lock] 줄은 그대로 둔다
  static Map<String, int> reroll(EquipItem it, math.Random rng, {String? lock, int fallbackAct = 1}) {
    final old = it.extras;
    final out = <String, int>{};
    if (lock != null && old.containsKey(lock)) out[lock] = old[lock]!;
    final rareN = old.keys.where((k) => ExtraRules.isRare(k) && k != lock).length;
    final normalN = old.keys.where((k) => !ExtraRules.isRare(k) && k != lock).length;
    final g = it.grade;
    if (legacy(it)) {
      // 보스 세트: 예전 5능력 (등급마다 범위)
      final (lo, hi) = switch (g) {
        EquipGrade.white => (0, 0),
        EquipGrade.green => (1, 2),
        EquipGrade.blue => (1, 3),
        EquipGrade.purple => (2, 3),
        EquipGrade.orange => (2, 4),
      };
      final keys = [for (final k in EquipmentRules.statKeys) if (!out.containsKey(k)) k]..shuffle(rng);
      for (final k in keys.take(normalN + rareN)) {
        out[k] = lo + rng.nextInt(hi - lo + 1);
      }
      return out;
    }
    final act = actOf(it, fallbackAct);
    final mon = monsterOf(it);
    final fav = mon == null ? const <String>[] : ExtraRules.favoredOf(mon);
    for (var i = 0; i < normalN; i++) {
      final pool = [
        for (final k in ExtraRules.rollable)
          if (!out.containsKey(k)) ...List.filled(fav.contains(k) ? 4 : 1, k),
      ];
      if (pool.isEmpty) break;
      final k = pool[rng.nextInt(pool.length)];
      final (lo, hi) = ExtraRules.rangeOf(k, act, g);
      out[k] = lo + rng.nextInt(hi - lo + 1);
    }
    for (var i = 0; i < rareN; i++) {
      final pool = [for (final k in ExtraRules.rares) if (!out.containsKey(k)) k];
      if (pool.isEmpty) break;
      final k = pool[rng.nextInt(pool.length)];
      final (lo, hi) = ExtraRules.rangeOf(k, act, g);
      out[k] = lo + rng.nextInt(hi - lo + 1);
    }
    return out;
  }
}

/// 분해 덤 (12-11 대표 결정) — 장비 하나마다 한 번. 화면에는 미리 보이지 않는다
abstract final class SalvageRules {
  /// 등급마다 덤 확률
  static double chance(EquipGrade g) => switch (g) {
        EquipGrade.white => 0.10,
        EquipGrade.green => 0.15,
        EquipGrade.blue => 0.20,
        EquipGrade.purple => 0.25,
        EquipGrade.orange => 0.30,
      };

  /// 덤 후보에서 빼는 것 (보스 장비 조각 · 보스 전용 재료)
  static bool _bossOnly(MaterialId m) =>
      m.name.startsWith('boss') ||
      const {
        MaterialId.skyStone,
        MaterialId.golemCore,
        MaterialId.hydraScale,
        MaterialId.wyvernClaw,
        MaterialId.krakenPearl,
        MaterialId.cartWheel,
        MaterialId.elderBark,
        MaterialId.captainCrest,
        MaterialId.undyingEmber,
        MaterialId.giantLight,
        MaterialId.ancientScale,
        MaterialId.lichRelic,
        MaterialId.tortoiseShell,
        MaterialId.hollowPlate,
      }.contains(m);

  /// 덤 굴리기 (없으면 null): 마석 · 재료 하나 1개 (마석은 2개일 수 있음)
  static ({int manaStones, MaterialId? material})? roll(EquipItem it, math.Random rng) {
    if (rng.nextDouble() >= chance(it.grade)) return null;
    final high = it.grade.index >= EquipGrade.blue.index;
    if (high && rng.nextBool()) {
      final e = it.element ?? Element.values[rng.nextInt(Element.values.length)];
      return (manaStones: 0, material: Materials.elementGem(e));
    }
    return _extra(it, rng);
  }

  /// 넣은 재료 하나 더
  static ({int manaStones, MaterialId? material}) _extra(EquipItem it, math.Random rng) {
    final rec = {...it.materialsUsed.keys, ...it.enhanceMats.keys};
    if (rec.isEmpty) {
      // 넣은 재료 기록이 없는 장비: 몬스터 장비는 그 몬스터의 흔한 재료 1, 그 밖은 마석 2
      final mon = RefineRules.monsterOf(it);
      if (mon != null) {
        final common = LootRules.dropsOf(mon).common;
        if (common.isNotEmpty) return (manaStones: 0, material: common[rng.nextInt(common.length)]);
      }
      return (manaStones: 2, material: null);
    }
    final cands = [
      for (final k in rec)
        if (Materials.byName(k) case final m? when !_bossOnly(m)) m,
    ];
    if (cands.isEmpty) return (manaStones: 1, material: null);
    return (manaStones: 0, material: cands[rng.nextInt(cands.length)]);
  }
}
