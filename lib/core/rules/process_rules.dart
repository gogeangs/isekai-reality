import 'materials.dart';

/// 재료 가공 하나 (11-11 #59)
class ProcessRecipe {
  const ProcessRecipe({
    required this.id,
    required this.output,
    required this.inputs,
    required this.gold,
    required this.label,
    this.smithy = false,
    this.anyOf = const [],
    this.anyCount = 0,
    this.count = 1,
  });

  /// 만들어지는 개수
  final int count;

  final String id;
  final MaterialId output;

  /// 정해진 재료 (재료 → 개수)
  final Map<MaterialId, int> inputs;

  /// 「아무거나」 재료 (젤리 아무거나 5개)
  final List<MaterialId> anyOf;
  final int anyCount;

  final int gold;
  final String label;

  /// 대장간 가공이면 true, 공방 가공이면 false
  final bool smithy;
}

class ProcessRules {
  ProcessRules._();

  static const jellies = [
    MaterialId.slimeJelly,
    MaterialId.fireJelly,
    MaterialId.waterJelly,
    MaterialId.windJelly,
    MaterialId.mudJelly,
    MaterialId.lightJelly,
    MaterialId.darkJelly,
    MaterialId.iceJelly,
    MaterialId.thunderJelly,
    MaterialId.metalJelly,
    MaterialId.poisonJelly,
  ];

  static const List<ProcessRecipe> all = [
    ProcessRecipe(
        id: 'ingot',
        output: MaterialId.ironIngot,
        inputs: {MaterialId.ironShard: 3},
        gold: 10,
        label: '철 조각 3 + 금화 10',
        smithy: true),
    // 묶음 97 #489: 막마다 주괴
    ProcessRecipe(
        id: 'silverIngot',
        output: MaterialId.silverIngot,
        inputs: {MaterialId.silverOre: 3},
        gold: 20,
        label: '은 광석 3 + 금화 20',
        smithy: true),
    ProcessRecipe(
        id: 'darkIronIngot',
        output: MaterialId.darkIronIngot,
        inputs: {MaterialId.darkIronOre: 3},
        gold: 35,
        label: '흑철 광석 3 + 금화 35',
        smithy: true),
    ProcessRecipe(
        id: 'mithrilIngot',
        output: MaterialId.mithrilIngot,
        inputs: {MaterialId.mithrilOre: 3},
        gold: 80,
        label: '미스릴 광석 3 + 금화 80',
        smithy: true),
    ProcessRecipe(
        id: 'wood',
        output: MaterialId.hardWood,
        inputs: {MaterialId.twig: 4},
        gold: 10,
        label: '나뭇가지 4 + 금화 10',
        smithy: true),
    ProcessRecipe(
        id: 'leatherRat',
        output: MaterialId.tannedLeather,
        inputs: {MaterialId.ratHide: 3},
        gold: 10,
        label: '쥐 가죽 3 + 금화 10',
        smithy: true),
    ProcessRecipe(
        id: 'leatherBoar',
        output: MaterialId.tannedLeather,
        inputs: {MaterialId.toughHide: 2},
        gold: 10,
        label: '질긴 가죽 2 + 금화 10',
        smithy: true),
    ProcessRecipe(
        id: 'extract',
        output: MaterialId.herbExtract,
        inputs: {MaterialId.herb: 5},
        gold: 10,
        label: '약초 5 + 금화 10'),
    ProcessRecipe(
        id: 'essence',
        output: MaterialId.essence,
        inputs: {},
        anyOf: jellies,
        anyCount: 5,
        gold: 20,
        label: '젤리 아무거나 5 (많은 것부터) + 금화 20'),
    ProcessRecipe(
        id: 'glowFire',
        output: MaterialId.glowFireCore,
        inputs: {MaterialId.fireCore: 3},
        gold: 50,
        label: '불꽃 코어 3 + 금화 50'),
    ProcessRecipe(
        id: 'glowWater',
        output: MaterialId.glowWaterCore,
        inputs: {MaterialId.waterCore: 3},
        gold: 50,
        label: '물방울 코어 3 + 금화 50'),
    ProcessRecipe(
        id: 'glowWind',
        output: MaterialId.glowWindCore,
        inputs: {MaterialId.windCore: 3},
        gold: 50,
        label: '바람 코어 3 + 금화 50'),
    ProcessRecipe(
        id: 'glowEarth',
        output: MaterialId.glowEarthCore,
        inputs: {MaterialId.earthCore: 3},
        gold: 50,
        label: '대지 코어 3 + 금화 50'),
    ProcessRecipe(
        id: 'glowLight',
        output: MaterialId.glowLightCore,
        inputs: {MaterialId.lightCore: 3},
        gold: 50,
        label: '빛의 코어 3 + 금화 50'),
    ProcessRecipe(
        id: 'glowShadow',
        output: MaterialId.glowShadowCore,
        inputs: {MaterialId.shadowCore: 3},
        gold: 50,
        label: '그림자 코어 3 + 금화 50'),
    // 묶음 82 #395: 장신구 강화 재료 — 미궁 석재로 빛바랜 룬석
    ProcessRecipe(
        id: 'runeStone',
        output: MaterialId.runeStone,
        inputs: {MaterialId.labyrinthStone: 4},
        gold: 40,
        smithy: true,
        label: '미궁 석재 4 + 금화 40'),
    // 11-11 #56 채집 귀한 재료 → 가공 재료 2개
    ProcessRecipe(
        id: 'manaOre',
        output: MaterialId.ironIngot,
        inputs: {MaterialId.manaOre: 1},
        gold: 10,
        count: 2,
        smithy: true,
        label: '마력 광석 1 + 금화 10 → 철 주괴 2'),
    ProcessRecipe(
        id: 'sturdyKnot',
        output: MaterialId.hardWood,
        inputs: {MaterialId.sturdyKnot: 1},
        gold: 10,
        count: 2,
        smithy: true,
        label: '튼튼한 옹이 1 + 금화 10 → 단단한 목재 2'),
    ProcessRecipe(
        id: 'dewHerb',
        output: MaterialId.herbExtract,
        inputs: {MaterialId.dewHerb: 1},
        gold: 10,
        count: 2,
        label: '이슬 맺힌 약초 1 + 금화 10 → 약초 진액 2'),
    ProcessRecipe(
        id: 'riverPearl',
        output: MaterialId.essence,
        inputs: {MaterialId.riverPearl: 1},
        gold: 10,
        count: 2,
        label: '강의 진주 1 + 금화 10 → 정제 에센스 2'),
    ProcessRecipe(
        id: 'glowIce',
        output: MaterialId.glowIceCore,
        inputs: {MaterialId.iceCore: 3},
        gold: 50,
        label: '얼음 코어 3 + 금화 50'),
    ProcessRecipe(
        id: 'glowThunder',
        output: MaterialId.glowThunderCore,
        inputs: {MaterialId.thunderCore: 3},
        gold: 50,
        label: '번개 코어 3 + 금화 50'),
    ProcessRecipe(
        id: 'glowMetal',
        output: MaterialId.glowMetalCore,
        inputs: {MaterialId.metalCore: 3},
        gold: 50,
        label: '금속 코어 3 + 금화 50'),
    ProcessRecipe(
        id: 'glowPoison',
        output: MaterialId.glowPoisonCore,
        inputs: {MaterialId.poisonCore: 3},
        gold: 50,
        label: '독 코어 3 + 금화 50'),
  ];

  /// 묶음 100 #527: 가공에 걸리는 시간 (분, 직업 할인 전)
  /// 공방: 약초 진액 · 정제 에센스 5분, 빛나는 코어 30분 / 대장간: 철 주괴 · 단단한 목재 · 무두질한 가죽 5분,
  /// 은 주괴 10분, 흑철 주괴 30분, 미스릴 주괴 1시간, 빛바랜 룬석 30분 (묶음 101 #529: 10 → 30)
  static int minutesOf(ProcessRecipe r) => switch (r.output) {
        MaterialId.herbExtract || MaterialId.essence => 5,
        MaterialId.ironIngot || MaterialId.hardWood || MaterialId.tannedLeather => 5,
        MaterialId.silverIngot => 10,
        MaterialId.darkIronIngot => 30,
        MaterialId.mithrilIngot => 60,
        MaterialId.runeStone => 30,
        _ => 30, // 빛나는 코어
      };

  /// 직업(공방 연금술사 · 대장간 대장장이)이면 절반 (변환 제단 alchemistTime 과 같은 값)
  static const double jobTime = 0.5;

  /// 바로 완료는 걸리는 시간(직업 할인 뒤)이 이만큼 이상인 가공만
  static const int rushFromMinutes = 30;

  /// 바로 완료 값: 마석 1개 (원정 바로 돌아오기와 같은 값)
  static const int rushStones = 1;

  /// 묶음 101 #529: 「바로」 광고는 하루 5번까지 (자정에 다시 · 공방 · 대장간 합쳐서)
  static const int rushAdsPerDay = 5;

  static String bench(ProcessRecipe r) => r.smithy ? 'smithy' : 'workshop';

  static ProcessRecipe? byId(String id) {
    for (final r in all) {
      if (r.id == id) return r;
    }
    return null;
  }

  /// 가진 재료로 쓸 것 (아무거나 재료는 많은 것부터). 모자라면 null.
  static Map<MaterialId, int>? use(
      ProcessRecipe r, Map<MaterialId, int> have) {
    for (final e in r.inputs.entries) {
      if ((have[e.key] ?? 0) < e.value) return null;
    }
    final out = {...r.inputs};
    if (r.anyCount > 0) {
      final pool = [
        for (final m in r.anyOf)
          if ((have[m] ?? 0) > 0) m,
      ]..sort((a, b) => (have[b] ?? 0).compareTo(have[a] ?? 0));
      var need = r.anyCount;
      for (final m in pool) {
        if (need <= 0) break;
        final take = (have[m]! < need) ? have[m]! : need;
        out[m] = (out[m] ?? 0) + take;
        need -= take;
      }
      if (need > 0) return null;
    }
    return out;
  }
}
