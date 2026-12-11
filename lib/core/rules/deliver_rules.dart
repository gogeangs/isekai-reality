import 'bag_rules.dart';
import 'element_rules.dart';
import 'estate_dev_rules.dart';
import 'field_monster_rules.dart';
import 'harvest_rules.dart';
import 'materials.dart';
import 'monsters.dart';
import 'place_grid.dart';
import 'quest_rules.dart';

/// #588 납품 의뢰 (조합 의뢰의 한 종류): 「재료 N개 건네기」.
/// 내 레벨 단계(필드 1~5단계)에서 얻을 수 있는 재료 하나. 받을 때 레벨로 목표 수를 고정.
abstract final class DeliverRules {
  /// 의뢰 id 앞머리 (뒤는 재료 이름 — 'deliver:shadeMushroom')
  static const String prefix = 'deliver:';

  /// 기본 금화 (규칙서 7장 · 대표 결정 12-12: 60. 레벨 보상 배수는 받을 때)
  static const int baseGold = 60;

  /// 귀한 재료가 나올 확률
  static const double rareChance = 0.20;

  /// 쓸 곳이 적은 재료는 3배 자주
  static const int lowUseWeight = 3;

  /// 건넨 재료를 잡화상에 파는 값(기본 값)의 1.5배를 금화로 더
  static const double sellBonus = 1.5;

  /// 흔한 재료 기본 목표 수 (× 난도 배수, 최대 2배)
  static const int commonBase = 5;

  /// 귀한 재료 목표 수: Lv.49 까지 1 · Lv.50 부터 2
  static int rareTarget(int lv) => lv >= 50 ? 2 : 1;

  static const List<MaterialId> lowUse = [
    MaterialId.poisonMushroom,
    MaterialId.relicSeal,
    MaterialId.ancientShard,
    MaterialId.roughGem,
    MaterialId.breezeBloom,
    MaterialId.springPetal,
    MaterialId.summerPetal,
    MaterialId.autumnPetal,
    MaterialId.winterPetal,
    MaterialId.slimeCore,
    MaterialId.glossyFur,
    MaterialId.poisonGland,
    MaterialId.sleepPowder,
    MaterialId.goldenRabbitFur,
    MaterialId.batFang,
  ];

  /// 나오지 않는 것 (스킬북 · 책장 · 보스 · 알 · 하늘 · 진화의 돌 · 3막 지역 · 파티 · 레이드 · 특산물 · 가공 재료)
  static bool excluded(MaterialId m) {
    final i = Materials.info(m);
    if (i.processed) return true;
    final n = m.name;
    if (n.startsWith('boss') || n.startsWith('shard') || n.startsWith('rareBook')) return true;
    if (n.toLowerCase().contains('egg')) return true;
    if (EstateDevRules.specialties.contains(m)) return true;
    return _blocked.contains(m);
  }

  static const Set<MaterialId> _blocked = {
    MaterialId.oldPage,
    MaterialId.evoStone,
    // 하늘
    MaterialId.skyFeather, MaterialId.skyStone, MaterialId.cloudCrystal, MaterialId.stormCore,
    MaterialId.sunDew, MaterialId.frostCrystal, MaterialId.fallsPearl, MaterialId.hollowPlate,
    // 3막 지역
    MaterialId.stardust, MaterialId.cartWheel, MaterialId.elderBark, MaterialId.captainCrest,
    MaterialId.undyingEmber,
    // 파티 · 레이드
    MaterialId.golemCore, MaterialId.hydraScale, MaterialId.wyvernClaw, MaterialId.krakenPearl,
    MaterialId.giantLight, MaterialId.ancientScale, MaterialId.lichRelic, MaterialId.tortoiseShell,
    // 가공으로 만드는 것 (빛나는 코어 · 진액 등은 processed 로도 빠짐)
    MaterialId.labyrinthCore,
  };

  /// 1단계 지도 몬스터 (블록 몬스터 · 속성 슬라임 · 밤 나비)
  static const List<MonsterId> tierOne = [
    MonsterId.ashSlime, MonsterId.giantRat, MonsterId.hornRabbit, MonsterId.babyBoar, MonsterId.labyrinthBat,
    MonsterId.fireSlime, MonsterId.waterSlime, MonsterId.windSlime, MonsterId.earthSlime, MonsterId.iceSlime,
    MonsterId.thunderSlime, MonsterId.metalSlime, MonsterId.poisonSlime, MonsterId.lightSlime, MonsterId.darkSlime,
    MonsterId.shadowButterfly,
  ];

  /// 그 단계와 아래 단계의 지도 몬스터
  static List<MonsterId> monstersUpTo(int tier) {
    final out = <MonsterId>[...tierOne];
    for (var t = 2; t <= tier; t++) {
      for (final land in [null, ...LandKind.values]) {
        for (final m in FieldMonsterRules.tierLand(t, land)) {
          if (!out.contains(m)) out.add(m);
        }
      }
      for (final m in FieldMonsterRules.tierNight(t)) {
        if (!out.contains(m)) out.add(m);
      }
      if (t == 5 && !out.contains(MonsterId.basilisk)) out.add(MonsterId.basilisk);
    }
    return out;
  }

  /// 채집 자리 하나의 재료 (기본 · 귀한 것)
  static List<MaterialId> harvestMats(HarvestKind k, int oreAct) => switch (k) {
        HarvestKind.mushroom => const [MaterialId.shadeMushroom, MaterialId.poisonMushroom, MaterialId.moonMushroom],
        HarvestKind.flower => const [
            MaterialId.springPetal, MaterialId.summerPetal, MaterialId.autumnPetal, MaterialId.winterPetal,
            MaterialId.sunPollen, MaterialId.breezeBloom,
          ],
        HarvestKind.gem => [MaterialId.roughGem, for (final e in Element.values) Materials.elementGem(e)],
        HarvestKind.relic => const [MaterialId.ancientShard, MaterialId.relicSeal],
        HarvestKind.herb => const [
            MaterialId.herb, MaterialId.gortRoot, MaterialId.silvaFern, MaterialId.mireaGrass,
            MaterialId.zephiraLeaf, MaterialId.noctiGrass, MaterialId.dewHerb, MaterialId.mandragora,
          ],
        HarvestKind.ore => [
            for (var a = 1; a <= oreAct.clamp(1, 4); a++) HarvestRules.mainOre(a),
            MaterialId.manaOre,
            if (HarvestRules.goldOreChance(oreAct) > 0) MaterialId.goldOre,
            if (HarvestRules.starIronChance(oreAct) > 0) MaterialId.starIron,
          ],
        HarvestKind.wood => const [MaterialId.twig, MaterialId.sturdyKnot],
        HarvestKind.water => const [MaterialId.waterJelly, MaterialId.riverPearl],
      };

  /// 미궁 던전 재료
  static const List<MaterialId> dungeonMats = [
    MaterialId.batWing,
    MaterialId.wardenShard,
    MaterialId.labyrinthStone,
  ];

  /// 내 단계에서 얻을 수 있는 재료 (흔한 것 · 귀한 것)
  static ({List<MaterialId> common, List<MaterialId> rare}) pool(
      {required int level, required Set<HarvestKind> openKinds, required int oreAct}) {
    final tier = FieldMonsterRules.tierOf(level);
    final all = <MaterialId>{};
    for (final m in monstersUpTo(tier)) {
      final d = LootRules.dropsOf(m);
      all.addAll(d.common);
      all.add(d.rare);
    }
    for (final k in openKinds) {
      all.addAll(harvestMats(k, oreAct));
    }
    all.addAll(dungeonMats);
    final ok = [for (final m in all) if (!excluded(m)) m];
    return (
      common: [for (final m in ok) if (!Materials.info(m).rare) m],
      rare: [for (final m in ok) if (Materials.info(m).rare) m],
    );
  }

  /// [h] (해시)로 재료 하나를 고른다 — 귀한 재료 20% · 쓸 곳이 적은 재료 3배
  static MaterialId? pick(int h, ({List<MaterialId> common, List<MaterialId> rare}) p) {
    final rare = p.rare.isNotEmpty && (p.common.isEmpty || (h % 10000) / 10000 < rareChance);
    final list = rare ? p.rare : p.common;
    if (list.isEmpty) return null;
    final weighted = [
      for (final m in list) ...List.filled(lowUse.contains(m) ? lowUseWeight : 1, m),
    ];
    return weighted[(h ~/ 10007) % weighted.length];
  }

  /// 목표 수 (받을 때 레벨로)
  static int target(MaterialId m, int level) =>
      Materials.info(m).rare ? rareTarget(level) : QuestRules.hardOf(commonBase, level);

  /// 건넨 재료 값의 1.5배 (기본 파는 값, 반올림)
  static int bonusGold(MaterialId m, int n) => (BagRules.materialPrice(m) * n * sellBonus).round();

  static MaterialId? materialOf(String? id) =>
      id != null && id.startsWith(prefix) ? Materials.byName(id.substring(prefix.length)) : null;

  static bool isDeliver(String? id) => id != null && id.startsWith(prefix);

  /// 주문 주인과 글 (재료 종류에 맞춰)
  static String orderLine(MaterialId m) {
    final n = m.name;
    if (n.endsWith('Petal') || m == MaterialId.sunPollen || m == MaterialId.breezeBloom) {
      return '꽃집 주인의 주문이에요. 가게 창가를 꽃으로 꾸미고 싶대요.';
    }
    if (n.endsWith('Mushroom')) return '마을 요리사의 주문이에요. 오늘 저녁 버섯 요리에 쓴대요.';
    if (m == MaterialId.ancientShard || m == MaterialId.relicSeal) {
      return '떠돌이 학자의 주문이에요. 옛 글씨를 맞춰 보고 싶대요.';
    }
    if (n.startsWith('gem') || m == MaterialId.roughGem || n.endsWith('Ore') || m == MaterialId.ironShard ||
        m == MaterialId.starIron) {
      return '보석 세공사의 주문이에요. 반지에 박을 돌을 고르고 있대요.';
    }
    if (const {
      MaterialId.herb, MaterialId.gortRoot, MaterialId.silvaFern, MaterialId.mireaGrass, MaterialId.zephiraLeaf,
      MaterialId.noctiGrass, MaterialId.dewHerb, MaterialId.mandragora,
    }.contains(m)) {
      return '약방 할머니의 주문이에요. 달여 둘 약초가 떨어졌대요.';
    }
    if (const {MaterialId.twig, MaterialId.sturdyKnot, MaterialId.waterJelly, MaterialId.riverPearl}.contains(m)) {
      return '목수 아저씨의 주문이에요. 고칠 데가 많대요.';
    }
    return '이웃 마을 행상인의 주문이에요. 장에 내다 팔 물건을 모으고 있대요.';
  }
}
