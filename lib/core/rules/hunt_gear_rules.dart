import 'boss_gear_rules.dart';
import 'equipment_rules.dart';
import 'materials.dart';
import 'mon_gear_rules.dart';
import 'monsters.dart';

/// 묶음 115 사냥 장비 7종 (규칙서 부록 — 새 장비 16종 2장).
/// 새 몬스터 일곱 종의 전리품 재료로 대장간 「제작」에서 만든다 (실패 없음).
/// 그 전리품을 한 번이라도 얻은 장비만 제작 목록에 보인다.
abstract final class HuntGearRules {
  /// 장비 → 몬스터 (단계는 그 몬스터의 단계)
  static const Map<EquipBase, MonsterId> monsterOf = {
    EquipBase.huntToadGloves: MonsterId.marshToad,
    EquipBase.huntLanternRing: MonsterId.wanderLantern,
    EquipBase.huntOwlHood: MonsterId.nightOwl,
    EquipBase.huntCrabArmor: MonsterId.bigClawCrab,
    EquipBase.huntCrystalGauntlets: MonsterId.crystalGolem,
    EquipBase.huntStormBoots: MonsterId.stormHawk,
    EquipBase.huntYetiCloak: MonsterId.snowYeti,
  };

  static int tierOf(MonsterId m) => switch (m) {
        MonsterId.marshToad || MonsterId.wanderLantern || MonsterId.nightOwl => 2,
        MonsterId.bigClawCrab => 3,
        MonsterId.crystalGolem || MonsterId.stormHawk => 4,
        _ => 5,
      };

  static bool isHunt(EquipBase b) => monsterOf.containsKey(b);

  /// 이 장비를 만드는 전리품 재료
  static MaterialId trophyOf(EquipBase b) => LootRules.trophyOf(monsterOf[b]!)!;

  static EquipBaseInfo _g(EquipBase id, String name, EquipSlot slot,
      {required Map<MaterialId, int> recipe,
      required int gold,
      double crit = 0,
      double evade = 0,
      double speed = 0,
      double extraHp = 0,
      double extraReduce = 0,
      double extraAttack = 0,
      required String trait}) {
    // 기본 능력은 인간형 몬스터 장비와 같은 식: 부위 기본값 × 단계 배수 × 0.9 + 특성
    final b = BossGearRules.baseStat(slot);
    final k = MonGearRules.tierMult(tierOf(monsterOf[id]!)) * MonGearRules.powerShare;
    double r(double v) => (v * 1000).round() / 1000;
    return EquipBaseInfo(
      id: id,
      name: name,
      slot: slot,
      recipe: recipe,
      gold: gold,
      attack: r(b.attack * k + extraAttack),
      reduce: r(b.reduce * k + extraReduce),
      maxHp: r(b.maxHp * k + extraHp),
      crit: crit,
      evade: evade,
      speed: speed,
      trait: trait,
      asset: 'equip_${id.name}',
    );
  }

  static final List<EquipBaseInfo> infos = [
    _g(EquipBase.huntToadGloves, '두꺼비 가죽 장갑', EquipSlot.hands,
        recipe: {MaterialId.toadHide: 3, MaterialId.waterJelly: 4, MaterialId.tannedLeather: 1},
        gold: 300, extraHp: 0.03, trait: '미끈하지만 질겨요'),
    _g(EquipBase.huntLanternRing, '떠돌이 등불 고리', EquipSlot.accessory,
        recipe: {MaterialId.lanternWick: 3, MaterialId.lightJelly: 4, MaterialId.ironIngot: 1},
        gold: 300, evade: 0.02, trait: '눈이 부셔 빗맞게 해요'),
    _g(EquipBase.huntOwlHood, '올빼미 깃 두건', EquipSlot.head,
        recipe: {MaterialId.owlFeather: 3, MaterialId.windJelly: 4, MaterialId.tannedLeather: 1},
        gold: 300, crit: 0.02, trait: '어둠 속에서도 급소가 보여요'),
    _g(EquipBase.huntCrabArmor, '강게 등딱지 갑옷', EquipSlot.body,
        recipe: {MaterialId.crabShell: 4, MaterialId.waterJelly: 6, MaterialId.tannedLeather: 2},
        gold: 600, extraReduce: 0.015, speed: -0.05, trait: '아주 단단하지만 조금 느려요'),
    _g(EquipBase.huntCrystalGauntlets, '수정 건틀릿', EquipSlot.hands,
        recipe: {MaterialId.crystalShard: 3, MaterialId.lightJelly: 6, MaterialId.ironIngot: 2},
        gold: 800, extraAttack: 0.025, trait: '주먹에 힘이 실려요'),
    _g(EquipBase.huntStormBoots, '폭풍 깃 장화', EquipSlot.feet,
        recipe: {MaterialId.stormFeather: 3, MaterialId.windJelly: 6, MaterialId.tannedLeather: 2},
        gold: 800, speed: 0.10, trait: '바람처럼 먼저 움직여요'),
    _g(EquipBase.huntYetiCloak, '예티 털 망토', EquipSlot.body,
        recipe: {MaterialId.yetiFur: 4, MaterialId.iceJelly: 8, MaterialId.tannedLeather: 3},
        gold: 1500, extraHp: 0.05, trait: '두껍고 따뜻해서 잘 버텨요'),
  ];

  /// 얻은 적 있는 표시 (전리품을 처음 얻으면 그 장비가 제작 목록에 보임)
  static String trophyKey(MaterialId m) => 'trophy:${m.name}';
}
