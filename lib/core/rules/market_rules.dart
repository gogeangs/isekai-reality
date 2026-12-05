import 'dart:convert';
import 'dart:math' as math;

import '../models/armory.dart';
import 'alchemy_rules.dart';
import 'bag_rules.dart';
import 'boss_gear_rules.dart';
import 'building_rules.dart';
import 'equipment_rules.dart';
import 'job_rules.dart';
import 'materials.dart';
import 'region_rules.dart';
import 'tier_gear_rules.dart';
import 'town_rules.dart';

/// 거래소에 올리는 것 (묶음 58 #229)
enum MarketKind { mat, equip, item, egg, alc }

extension MarketKindLabel on MarketKind {
  String get label => switch (this) {
        MarketKind.mat => '재료',
        MarketKind.equip => '장비',
        MarketKind.item => '물약',
        MarketKind.egg => '알',
        MarketKind.alc => '공방 물약',
      };
}

/// 거래소 규칙 (묶음 58 #229). 돈이라 값 · 시세 · 수수료는 숫자로 보여 줌.
/// 서버(firebase/functions/src/market.js)도 같은 값을 [catalogJson] 으로 받아 다시 확인한다.
abstract final class MarketRules {
  /// 한 사람이 한 번에 올려 둘 수 있는 칸
  static const int slots = 5;

  /// 값을 정해 올린 물건이 기다리는 시간 · 경매 시간
  static const int fixedHours = 48;
  static const int auctionHours = 24;

  /// 팔리면 떼는 수수료 (바르칸과 단짝이면 조금 덜)
  static const double feeRate = 0.10;
  static const double feeRateBest = 0.07;

  /// 올릴 때 드는 금화: 값의 2% (가장 적게 10) · 바르칸의 상단 인장이 있으면 절반
  static const double listRate = 0.02;
  static const int listMin = 10;
  static const double sealListMult = 0.5;

  /// 값 한도: 잡화상에 파는 값(하나) × 이 배율 사이 (현금 거래 막기)
  static const double minMult = 0.5;
  static const double maxMult = 6.0;

  /// 경매 다음 입찰은 지금 값의 5% 이상 (가장 적게 1)
  static const double bidStep = 0.05;

  /// 알 하나의 기준 값 (잡화상엔 못 팖)
  static const int eggBase = 150;

  /// 한 번에 올리는 개수 (재료 · 물약)
  static const int maxQty = 99;

  static int listFee(int price, {bool seal = false}) {
    final f = math.max(listMin, (price * listRate).round());
    return seal ? math.max(1, (f * sealListMult).round()) : f;
  }

  static int saleFee(int price, {bool best = false}) =>
      (price * (best ? feeRateBest : feeRate)).round();

  // ───────────── 사고팔 수 있는 것

  /// 사고팔 수 있는 장비 (만들거나 몬스터가 떨어뜨리는 보통 장비).
  /// 보스 장비 · 잿빛 왕의 유품 · 마을 사람 특별 보상 · 첫 무기(받은 선물) · 지역 무기 · 이름 있는 장비는 안 됨
  static final Set<EquipBase> equipBases = {
    EquipBase.dagger,
    EquipBase.staff,
    EquipBase.cap,
    EquipBase.armor,
    EquipBase.gloves,
    EquipBase.boots,
    EquipBase.fangNecklace,
    EquipBase.wardenCharm,
    EquipBase.hornDagger,
    EquipBase.boarArmor,
    EquipBase.rabbitBoots,
    EquipBase.tuskNecklace,
    EquipBase.bow,
    // 묶음 59: 첫 무기 종류도 대장간에서 만든 것은 팖 (받은 것은 [EquipItem.gift] 로 막음)
    EquipBase.ironSword,
    EquipBase.woodAxe,
    EquipBase.ironSpear,
    EquipBase.baldrinWeapon,
    EquipBase.baldrinHead,
    EquipBase.baldrinBody,
    EquipBase.baldrinHands,
    EquipBase.baldrinFeet,
    EquipBase.baldrinAcc,
    for (final r in RegionRules.all) ...r.gear,
    // 묶음 99 #512: 단계 장비 (은 · 흑철 · 미스릴)
    for (final i in TierGearRules.infos) i.id,
    // 묶음 99 #511: 보스 세트 (잿빛 왕의 유품은 빼고)
    for (final set in BossGearRules.allSets)
      if (bossTradable.contains(set.id)) for (final p in set.parts) p.$1,
  };

  /// 묶음 99 #511: 거래소에 올릴 수 있는 보스 세트
  static const Set<BossSet> bossTradable = {
    BossSet.warden, BossSet.flame, BossSet.frost, BossSet.grove, BossSet.night, BossSet.storm, BossSet.sky, BossSet.party,
  };

  /// 묶음 99 #511: 보스 세트 기준 값 (강화 +0, 부위 배율 전) — 세트마다
  static int bossSetBase(BossSet s) => switch (s) {
        BossSet.warden => 600,
        BossSet.flame => 700,
        BossSet.frost => 800,
        BossSet.grove => 900,
        BossSet.night => 1000,
        BossSet.storm => 1100,
        BossSet.party => 1300,
        BossSet.sky => 1500,
        BossSet.ash => 0,
      };

  /// 부위 배율: 무기 1.3 · 몸 1.2 · 나머지 1
  static double slotMult(EquipSlot s) => switch (s) {
        EquipSlot.weapon => 1.3,
        EquipSlot.body => 1.2,
        _ => 1.0,
      };

  /// 보스 장비 한 부위의 기준 값 (강화 +0)
  static int? bossValue(EquipBase b) {
    final s = BossGearRules.setOf(b);
    if (s == null || !bossTradable.contains(s)) return null;
    return (bossSetBase(s) * slotMult(EquipmentRules.info(b).slot)).round();
  }

  /// 거래소 장비 기준 값: 보스 = 세트 값 · 그 밖 = 등급 값 × 단계 배율, 강화마다 +10%
  static int equipBase(EquipItem e) {
    final enh = 1 + 0.1 * e.enhance;
    if (bossValue(e.base) case final v?) return (v * enh).round();
    final g = BagRules.equipPrice(EquipItem(uid: '_', base: EquipBase.cap, grade: e.grade));
    return (g * TierGearRules.marketMult(e.base) * enh).round();
  }

  /// 사고팔 수 있는 가방 물건: 잡화상 물약만 (회복 · 기력 · 직업 기력). 공방 물약은 아직 안 됨
  static bool itemTradable(ShopItem i) {
    final info = TownRules.info(i);
    return TownRules.bagItems.contains(i) &&
        (info.hpRatio > 0 || info.mpRatio > 0 || info.jobMpRatio > 0);
  }

  static bool equipTradable(EquipItem e) => !e.gift && equipBases.contains(e.base);

  /// 묶음 59: 못 파는 재료 — 지역 무기 조각 (지역 무기는 직접 잡아서만)
  static const Set<MaterialId> blockedMats = {
    MaterialId.hollowPlate,
    MaterialId.cartWheel,
    MaterialId.elderBark,
    MaterialId.captainCrest,
    MaterialId.undyingEmber,
  };

  static bool matTradable(MaterialId m) => !blockedMats.contains(m) && !JobRules.isShard(m);

  /// 묶음 98 #501: 희귀 스킬북 거래소 기준 값 (잡화상 파는 값의 2배)
  static int rareBookBase(MaterialId m) => BagRules.materialPrice(m) * 2;

  /// 재료 하나의 기준 값 (희귀 스킬북은 따로)
  static int matBase(MaterialId m) => JobRules.isRareBookItem(m) ? rareBookBase(m) : BagRules.materialPrice(m);

  /// 묶음 59: 공방 물약 하나의 기준 값 (잡화상에도 있는 물약은 [MarketKind.item] 로)
  static const int alcBase = 40;

  static bool alcTradable(PotionId p) => !TownRules.bagItems.any((i) => i.name == p.name);

  // ───────────── 값

  /// 하나의 기준 값 (잡화상에 파는 값)
  static int base(MarketKind k, String key, {EquipItem? equip}) => switch (k) {
        MarketKind.mat => switch (Materials.byName(key)) {
            final m? => matBase(m),
            null => 0,
          },
        MarketKind.item => switch (ShopItem.values.where((i) => i.name == key).firstOrNull) {
            final i? => BagRules.itemPrice(i),
            null => 0,
          },
        MarketKind.equip => equip == null ? 0 : equipBase(equip),
        MarketKind.egg => eggBase,
        MarketKind.alc => alcBase,
      };

  static int minPrice(int base, int qty) => math.max(1, (base * qty * minMult).ceil());
  static int maxPrice(int base, int qty) => math.max(1, (base * qty * maxMult).floor());

  /// 서버가 함께 쓰는 표 (tool: test/batch58_test.dart 가 firebase/functions/src/market_catalog.json 과 같은지 확인)
  static String catalogJson() {
    final mats = {
      for (final m in Materials.all)
        if (matTradable(m.id)) m.id.name: matBase(m.id),
    };
    final alcs = {
      for (final p in PotionId.values)
        if (alcTradable(p)) p.name: alcBase,
    };
    final items = {
      for (final i in ShopItem.values)
        if (itemTradable(i)) i.name: BagRules.itemPrice(i),
    };
    // 잡화상에서 사면 재료가 되는 물건 (서버가 재료 개수를 셀 때)
    final shopMats = {
      for (final i in ShopItem.values)
        if (TownRules.info(i).material case final m?) i.name: m.name,
    };
    final out = {
      'slots': slots,
      'fixedHours': fixedHours,
      // 묶음 67 #271: 거래소 ★1 · ★2 · ★3
      'slotsByStar': [for (var i = 1; i <= 3; i++) BuildingRules.marketSlots(i)],
      'fixedHoursByStar': [for (var i = 1; i <= 3; i++) BuildingRules.marketFixedHours(i)],
      'auctionHours': auctionHours,
      'feeRate': feeRate,
      'feeRateBest': feeRateBest,
      'listRate': listRate,
      'listMin': listMin,
      'sealListMult': sealListMult,
      'minMult': minMult,
      'maxMult': maxMult,
      'bidStep': bidStep,
      'eggBase': eggBase,
      'maxQty': maxQty,
      'equipGradeBase': {
        for (final g in EquipGrade.values)
          g.name: BagRules.equipPrice(EquipItem(uid: '_', base: EquipBase.cap, grade: g)),
      },
      'equipBases': [for (final b in EquipBase.values) if (equipBases.contains(b)) b.name],
      // 묶음 99 #511 · #512: 보스 부위 값 · 단계 배율
      'equipValue': {
        for (final b in EquipBase.values)
          if (bossValue(b) case final v?) b.name: v,
      },
      'equipMult': {
        for (final b in EquipBase.values)
          if (TierGearRules.marketMult(b) != 1) b.name: TierGearRules.marketMult(b),
      },
      'equipNames': {
        for (final b in EquipBase.values)
          if (equipBases.contains(b)) b.name: EquipmentRules.info(b).name,
      },
      'mats': mats,
      'matNames': {for (final m in Materials.all) m.id.name: m.name},
      'items': items,
      'itemNames': {
        for (final i in ShopItem.values)
          if (itemTradable(i)) i.name: TownRules.info(i).name,
      },
      'shopMats': shopMats,
      'alcs': alcs,
      'alcNames': {for (final p in PotionId.values) if (alcTradable(p)) p.name: AlchemyRules.info(p).name},
    };
    return '${const JsonEncoder.withIndent('  ').convert(out)}\n';
  }
}
