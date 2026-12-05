import 'equipment_rules.dart';
import 'materials.dart';

/// 묶음 99 #512: 누구나 만드는 일반 장비 단계 (광석과 맞춰 4단계)
enum GearTier { iron, silver, darkIron, mithril }

extension GearTierInfo on GearTier {
  /// 열리는 막 (그 막 이야기가 열린 뒤, #495)
  int get act => index + 1;

  String get label => switch (this) {
        GearTier.iron => '철',
        GearTier.silver => '은',
        GearTier.darkIron => '흑철',
        GearTier.mithril => '미스릴',
      };

  /// 잠긴 칩 한 줄
  String get lockLine => '$act막 이야기가 열리면';

  MaterialId? get ingot => switch (this) {
        GearTier.iron => null,
        GearTier.silver => MaterialId.silverIngot,
        GearTier.darkIron => MaterialId.darkIronIngot,
        GearTier.mithril => MaterialId.mithrilIngot,
      };
}

/// 단계 장비 한 부위 (무기는 종류마다)
enum TierPart { head, body, hands, feet, acc, sword, axe, spear, dagger, staff, bow }

abstract final class TierGearRules {
  /// 단계 · 부위 → 장비
  static EquipBase? baseOf(GearTier t, TierPart p) => switch (t) {
        GearTier.iron => null,
        GearTier.silver => _silver[p.index],
        GearTier.darkIron => _dark[p.index],
        GearTier.mithril => _mithril[p.index],
      };

  static const _silver = [
    EquipBase.silverHead, EquipBase.silverBody, EquipBase.silverHands, EquipBase.silverFeet, EquipBase.silverAcc, //
    EquipBase.silverSword, EquipBase.silverAxe, EquipBase.silverSpear, EquipBase.silverDagger, EquipBase.silverStaff,
    EquipBase.silverBow,
  ];
  static const _dark = [
    EquipBase.darkironHead, EquipBase.darkironBody, EquipBase.darkironHands, EquipBase.darkironFeet, //
    EquipBase.darkironAcc, EquipBase.darkironSword, EquipBase.darkironAxe, EquipBase.darkironSpear,
    EquipBase.darkironDagger, EquipBase.darkironStaff, EquipBase.darkironBow,
  ];
  static const _mithril = [
    EquipBase.mithrilHead, EquipBase.mithrilBody, EquipBase.mithrilHands, EquipBase.mithrilFeet, //
    EquipBase.mithrilAcc, EquipBase.mithrilSword, EquipBase.mithrilAxe, EquipBase.mithrilSpear,
    EquipBase.mithrilDagger, EquipBase.mithrilStaff, EquipBase.mithrilBow,
  ];

  static final Map<EquipBase, (GearTier, TierPart)> _of = {
    for (final p in TierPart.values) ...{
      _silver[p.index]: (GearTier.silver, p),
      _dark[p.index]: (GearTier.darkIron, p),
      _mithril[p.index]: (GearTier.mithril, p),
    },
  };

  /// 그 장비의 단계 (철 단계 · 다른 장비는 null)
  static GearTier? tierOf(EquipBase b) => _of[b]?.$1;
  static TierPart? partOf(EquipBase b) => _of[b]?.$2;
  static bool isTier(EquipBase b) => _of.containsKey(b);

  /// 철 단계 (지금 대장간 장비)
  static List<EquipBaseInfo> ironList() => EquipmentRules.all;

  /// 단계 장비 무기 종류 (#hero_rig · 숙련 열쇠)
  static String? weaponKindOf(EquipBase b) => switch (partOf(b)) {
        TierPart.sword => 'sword',
        TierPart.axe => 'axe',
        TierPart.spear => 'spear',
        TierPart.dagger => 'dagger',
        TierPart.staff => 'staff',
        TierPart.bow => 'bow',
        _ => null,
      };

  // ───────────── 세기 (흰 +0, 같은 막 3막 지역 드롭과 비슷 · 보스 세트보다 조금 아래)

  static const _weapon = [0.0, 0.11, 0.15, 0.19];
  static const _head = [0.0, 0.035, 0.045, 0.06];
  static const _bodyR = [0.0, 0.075, 0.09, 0.105];
  static const _hand = [0.0, 0.03, 0.035, 0.05];
  static const _acc = [0.0, 0.085, 0.11, 0.14];

  static const _names = {
    GearTier.silver: ['은빛 투구', '은사슬 갑옷', '은 장갑', '은 장화', '초승달 은 목걸이', '은 검', '은 도끼', '은 창', '은 단검', '은 지팡이', '은 활'],
    GearTier.darkIron: ['흑철 투구', '흑철 갑옷', '흑철 건틀릿', '흑철 장화', '흑철 목걸이', '흑철 검', '흑철 도끼', '흑철 창', '흑철 단검', '흑철 지팡이', '흑철 활'],
    GearTier.mithril: ['미스릴 투구', '미스릴 갑옷', '미스릴 장갑', '미스릴 장화', '미스릴 목걸이', '미스릴 검', '미스릴 도끼', '미스릴 창', '미스릴 단검', '미스릴 지팡이', '미스릴 활'],
  };

  /// 재료: 그 단계 주괴 + 그 막 재료 + 금화
  static int ingots(TierPart p) => switch (p) {
        TierPart.body => 3,
        TierPart.head || TierPart.hands || TierPart.feet || TierPart.acc => 2,
        _ => 3,
      };
  static Map<MaterialId, int> actMats(GearTier t, TierPart p) {
    final weapon = p.index >= TierPart.sword.index;
    return switch (t) {
      GearTier.iron => const {},
      GearTier.silver => weapon ? {MaterialId.hardWood: 2} : {MaterialId.tannedLeather: 2},
      GearTier.darkIron => {MaterialId.manaOre: 2, if (weapon) MaterialId.hardWood: 1 else MaterialId.tannedLeather: 1},
      GearTier.mithril => {MaterialId.manaOre: 2, MaterialId.labyrinthCore: 1},
    };
  }

  static int gold(GearTier t, TierPart p) {
    final base = switch (p) {
      TierPart.body => 500,
      TierPart.head || TierPart.acc => 350,
      TierPart.hands || TierPart.feet => 300,
      _ => 600,
    };
    return switch (t) {
      GearTier.iron => 0,
      GearTier.silver => base,
      GearTier.darkIron => (base * 1.6).round(),
      GearTier.mithril => (base * 2.5).round(),
    };
  }

  static EquipBaseInfo _info(GearTier t, TierPart p) {
    final i = t.index;
    final base = baseOf(t, p)!;
    final w = _weapon[i];
    final (slot, attack, reduce, maxHp, crit, speed, faster, trait) = switch (p) {
      TierPart.head => (EquipSlot.head, 0.0, _head[i], 0.0, 0.0, 0.0, 0, null),
      TierPart.body => (EquipSlot.body, 0.0, _bodyR[i], 0.0, 0.0, 0.0, 0, null),
      TierPart.hands => (EquipSlot.hands, 0.0, _hand[i], 0.0, 0.0, 0.0, 0, null),
      TierPart.feet => (EquipSlot.feet, 0.0, _hand[i], 0.0, 0.0, 0.0, 0, null),
      TierPart.acc => (EquipSlot.accessory, 0.0, 0.0, _acc[i], 0.0, 0.0, 0, null),
      TierPart.sword => (EquipSlot.weapon, w, 0.0, 0.0, 0.0, 0.0, 0, '고르게 잘 베어요'),
      TierPart.axe => (EquipSlot.weapon, w + 0.02, 0.0, 0.0, -0.03, 0.0, 0, '느리지만 한 방이 세요'),
      TierPart.spear => (EquipSlot.weapon, w - 0.01, 0.0, 0.0, 0.0, 0.15, 0, '길게 먼저 찔러요'),
      TierPart.dagger => (EquipSlot.weapon, w - 0.01, 0.0, 0.0, 0.03, 0.0, 0, '가볍고 날렵하게 찔러요'),
      TierPart.staff => (EquipSlot.weapon, w - 0.02, 0.0, 0.0, 0.0, 0.0, 1, '스킬 게이지가 빨리 차올라요'),
      TierPart.bow => (EquipSlot.weapon, w - 0.01, 0.0, 0.0, 0.04, 0.0, 0, '멀리서 먼저 쏴요'),
    };
    // 소수 끝자리 (0.15 - 0.01 = 0.1399…) 정리
    double r3(double v) => (v * 1000).round() / 1000;
    return EquipBaseInfo(
      id: base,
      name: _names[t]![p.index],
      slot: slot,
      recipe: {t.ingot!: ingots(p), ...actMats(t, p)},
      gold: gold(t, p),
      attack: r3(attack),
      reduce: r3(reduce),
      maxHp: r3(maxHp),
      crit: r3(crit),
      speed: speed,
      skillFaster: faster,
      trait: trait,
      asset: 'equip_${base.name}',
    );
  }

  /// EquipmentRules 에 넣는 33부위
  static final List<EquipBaseInfo> infos = [
    for (final t in [GearTier.silver, GearTier.darkIron, GearTier.mithril])
      for (final p in TierPart.values) _info(t, p),
  ];

  /// 그 단계의 만들기 목록 (철은 지금 대장간 목록)
  static List<EquipBaseInfo> listOf(GearTier t) => t == GearTier.iron
      ? EquipmentRules.all
      : [for (final p in TierPart.values) EquipmentRules.info(baseOf(t, p)!)];

  /// 거래소 기준 값 배율 (등급 기준 값에 곱함)
  static double marketMult(EquipBase b) => switch (tierOf(b)) {
        GearTier.silver => 2,
        GearTier.darkIron => 3,
        GearTier.mithril => 5,
        _ => 1,
      };
}
