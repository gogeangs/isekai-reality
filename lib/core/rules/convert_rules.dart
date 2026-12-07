import 'alchemy_rules.dart';
import 'element_rules.dart';
import 'materials.dart';
import 'monsters.dart';

/// 공방 변환 종류 (제안서 5 확정)
enum ConvertKind { upgrade, exchange, refine, decompose }

extension ConvertKindLabel on ConvertKind {
  String get label => switch (this) {
        ConvertKind.upgrade => '상위 변환',
        ConvertKind.exchange => '같은 등급 교환',
        ConvertKind.refine => '마석 정제',
        ConvertKind.decompose => '분해',
      };
}

/// 변환 하나: 넣는 것 → 나오는 것, 금화, 걸리는 시간
class ConvertPlan {
  const ConvertPlan({
    required this.kind,
    required this.give,
    required this.get,
    this.giveManaStones = 0,
    this.getManaStones = 0,
    this.gold = 0,
    this.minutes = 0,
    this.givePotion,
  });

  final ConvertKind kind;
  final Map<MaterialId, int> give;
  final Map<MaterialId, int> get;
  final int giveManaStones;
  final int getManaStones;
  final int gold;

  /// 0이면 바로 끝난다 (분해)
  final int minutes;

  /// 분해하는 공방 물약 키
  final String? givePotion;
}

/// 공방 변환 규칙 (누구나, 금화와 시간이 든다)
class ConvertRules {
  ConvertRules._();

  /// 상위 변환: 같은 재료 3 → 그 몬스터의 귀한 재료 1 (금화 10, 10분)
  static const int upgradeCount = 3;
  static const int upgradeGold = 10;
  static const int upgradeMinutes = 10;

  /// 같은 등급 교환: 2 → 고른 것 1 (일반 금화 10·5분, 귀한 금화 30·15분)
  static const int exchangeCount = 2;
  static const int exchangeGoldCommon = 10;
  static const int exchangeGoldRare = 30;
  static const int exchangeMinutesCommon = 5;
  static const int exchangeMinutesRare = 15;

  /// 마석 정제: 마석 3 + 그 속성 코어 1 → 속성 마석 1 (금화 20, 20분)
  static const int refineManaStones = 3;
  static const int refineGold = 20;
  static const int refineMinutes = 20;


  static const double alchemistTime = 0.5;

  /// 몬스터가 떨어뜨리는 일반 재료 → 그 몬스터의 귀한 재료
  static final Map<MaterialId, MaterialId> upgradeMap = () {
    final m = <MaterialId, MaterialId>{};
    for (final id in MonsterId.values) {
      final d = LootRules.dropsOf(id);
      for (final c in d.common) {
        m.putIfAbsent(c, () => d.rare);
      }
    }
    return m;
  }();

  /// 채집 자리 · 밭에서 나오는 재료도 교환에 (몬스터 재료와 한데 섞음)
  static const List<MaterialId> gatherCommons = [
    MaterialId.shadeMushroom, MaterialId.poisonMushroom, // 버섯
    MaterialId.springPetal, MaterialId.summerPetal, MaterialId.autumnPetal, MaterialId.winterPetal, // 꽃잎
    MaterialId.gortRoot, MaterialId.silvaFern, MaterialId.mireaGrass, MaterialId.zephiraLeaf, MaterialId.noctiGrass, // 약초
  ];
  static const List<MaterialId> gatherRares = [
    MaterialId.moonMushroom, MaterialId.sunPollen, MaterialId.breezeBloom, MaterialId.dewHerb,
    MaterialId.mandragora, MaterialId.sturdyKnot, MaterialId.riverPearl,
  ];

  /// 교환에서 빼는 것: 광석 (몬스터가 떨어뜨려도)
  static const Set<MaterialId> noExchange = {MaterialId.ironShard};

  /// 교환할 수 있는 일반 재료·귀한 재료 (몬스터 재료 + 채집 재료)
  static List<MaterialId> get commons => [
        for (final m in upgradeMap.keys)
          if (!noExchange.contains(m)) m,
        for (final m in gatherCommons)
          if (!upgradeMap.containsKey(m)) m,
      ];
  static List<MaterialId> get rares => [
        ...{
          for (final m in upgradeMap.values)
            if (!noExchange.contains(m)) m,
          ...gatherRares,
          MaterialId.gemDark, MaterialId.stardust, // #550 보석 묶음
        },
      ];

  static bool isRare(MaterialId m) => Materials.info(m).rare;

  /// 교환 묶음 (#550): 같은 묶음끼리만 바꿈. 일반 ①~④ · 귀한 ⑤~⑧
  static const Map<String, List<MaterialId>> exchangeGroups = {
    '젤리': [
      MaterialId.slimeJelly, MaterialId.fireJelly, MaterialId.waterJelly, MaterialId.windJelly, MaterialId.mudJelly,
      MaterialId.lightJelly, MaterialId.darkJelly, MaterialId.iceJelly, MaterialId.thunderJelly, MaterialId.metalJelly,
      MaterialId.poisonJelly,
    ],
    '가죽 · 고기 · 뿔': [MaterialId.ratHide, MaterialId.toughHide, MaterialId.rabbitMeat, MaterialId.boarMeat, MaterialId.smallHorn],
    '날개 · 가루 · 조각': [MaterialId.batWing, MaterialId.butterflyDust, MaterialId.wardenShard],
    '식물': [
      MaterialId.twig, MaterialId.herb, MaterialId.gortRoot, MaterialId.silvaFern, MaterialId.mireaGrass, MaterialId.zephiraLeaf,
      MaterialId.noctiGrass, MaterialId.shadeMushroom, MaterialId.poisonMushroom,
      MaterialId.springPetal, MaterialId.summerPetal, MaterialId.autumnPetal, MaterialId.winterPetal,
    ],
    '코어': [
      MaterialId.slimeCore, MaterialId.fireCore, MaterialId.waterCore, MaterialId.windCore, MaterialId.earthCore,
      MaterialId.lightCore, MaterialId.shadowCore, MaterialId.iceCore, MaterialId.thunderCore, MaterialId.metalCore,
      MaterialId.poisonCore, MaterialId.labyrinthCore,
    ],
    '보석': [MaterialId.gemEarth, MaterialId.gemDark, MaterialId.stardust, MaterialId.riverPearl],
    '짐승': [MaterialId.glossyFur, MaterialId.goldenRabbitFur, MaterialId.smallTusk, MaterialId.batFang, MaterialId.sleepPowder],
    '귀한 식물': [
      MaterialId.moonMushroom, MaterialId.sunPollen, MaterialId.breezeBloom, MaterialId.dewHerb, MaterialId.mandragora,
      MaterialId.sturdyKnot,
    ],
  };

  /// 그 재료가 든 교환 묶음 (없으면 교환 안 됨)
  static List<MaterialId>? groupOf(MaterialId m) {
    for (final g in exchangeGroups.values) {
      if (g.contains(m)) return g;
    }
    return null;
  }

  /// 「무엇으로?」 목록: 같은 묶음에서 자기 빼고
  static List<MaterialId> exchangeTargets(MaterialId from) => [
        for (final m in groupOf(from) ?? const <MaterialId>[])
          if (m != from) m,
      ];

  static ConvertPlan? upgrade(MaterialId from) {
    final to = upgradeMap[from];
    if (to == null) return null;
    return ConvertPlan(
      kind: ConvertKind.upgrade,
      give: {from: upgradeCount},
      get: {to: 1},
      gold: upgradeGold,
      minutes: upgradeMinutes,
    );
  }

  static ConvertPlan? exchange(MaterialId from, MaterialId to) {
    if (from == to) return null;
    final g = groupOf(from);
    if (g == null || !g.contains(to)) return null;
    final rare = rares.contains(from);
    return ConvertPlan(
      kind: ConvertKind.exchange,
      give: {from: exchangeCount},
      get: {to: 1},
      gold: rare ? exchangeGoldRare : exchangeGoldCommon,
      minutes: rare ? exchangeMinutesRare : exchangeMinutesCommon,
    );
  }

  static ConvertPlan refine(Element e) => ConvertPlan(
        kind: ConvertKind.refine,
        give: {Materials.elementCore(e): 1},
        giveManaStones: refineManaStones,
        get: {Materials.elementStone(e): 1},
        gold: refineGold,
        minutes: refineMinutes,
      );


  /// 공방 물약 분해 (수상한 물약도 약초 1)
  static ConvertPlan decomposePotion(String key) {
    final q = AlchemyRules.parseKey(key)?.quality ?? PotionQuality.normal;
    return ConvertPlan(
      kind: ConvertKind.decompose,
      give: const {},
      givePotion: key,
      get: const {MaterialId.herb: 1},
      getManaStones: q == PotionQuality.normal ? 0 : 1,
    );
  }
}
