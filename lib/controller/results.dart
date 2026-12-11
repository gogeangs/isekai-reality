part of '../app_controller.dart';

/// 대장간 속성 작업 결과
enum SmithResult { ok, failed, cannot }

/// 대장간에서 만들거나 강화할 수 있는지
/// [notSmith] 보스 장비는 대장장이(주 · 보조 직업)만 만듦
enum CraftCheck { ok, materials, manaStones, gold, maxed, bagFull, notSmith }

/// #590 세공할 수 있는지
enum RefineCheck { ok, notAllowed, gems, gold, materials }

/// #594 분해 결과 (덤은 따로 — 결과 창에만 보임)
class SalvageResult {
  const SalvageResult({
    this.count = 0,
    this.manaStones = 0,
    this.materials = const {},
    this.bonusManaStones = 0,
    this.bonus = const {},
  });
  final int count;
  final int manaStones;
  final Map<MaterialId, int> materials;
  final int bonusManaStones;
  final Map<MaterialId, int> bonus;
  bool get hasBonus => bonusManaStones > 0 || bonus.isNotEmpty;
}

/// 보스 장비 만들기 결과 (실패면 item 이 null 이고 line 이 대장장이의 말)
class BossCraftResult {
  const BossCraftResult({this.item, this.line});
  final EquipItem? item;
  final String? line;
  bool get ok => item != null;
}

/// 가마솥에서 꺼낸 것
class BrewResult {
  const BrewResult(
      {this.potion,
      this.perfect = false,
      this.quality = PotionQuality.normal,
      this.suspicious,
      this.count = 1,
      this.discovered = false});

  final PotionId? potion;
  final bool perfect;

  /// 품질
  final PotionQuality quality;

  /// 수상한 물약 키 (맞지 않는 조합)
  final String? suspicious;
  final int count;

  /// 이번에 처음 만든 물약 (레시피 책에 올랐다)
  final bool discovered;
}

/// 정령 원정을 보낼 수 있는지
/// tired = 원정에서 져서 쉬는 중인 펫
enum ExpeditionCheck {
  ok, needsLocation, notEnoughMp, busy, tired, training, noHp,

  /// 묶음 115 상인에게 닿기 전에 상인이 떠나요 (「늦어요」)
  late,
}

/// Lv.1~2 튜토리얼 단계 . 저장 값 순서이므로 바꾸지 않는다.
/// done: 끝났거나 기존 사용자 · hunt: 바로 옆 몬스터와 첫 전투 ·
/// bag: 결과·가방 보기 · expedition: 정령 원정으로 두 번째 몬스터
/// 저장값은 순서 번호라 새 단계는 끝에 붙인다
enum TutorialStep { done, hunt, bag, expedition, intro }

/// 레벨에 따라 여는 기능
/// 레벨로 열리는 기능과 그 안내. stats 는 Lv.2 능력치 나누기 안내
enum Feature {
  stats,
  smithy,
  board,
  harvest,
  // 돋보기(lens) 지움 — 저장된 이름은 읽을 때 무시
  // Lv.7 약초 덤불·연금술 공방 · Lv.8 광석 · Lv.9 나무·물가 · Lv.10 고대 유물
  alchemy,
  ore,
  wood,
  relic,
}

class ExpeditionPlan {
  const ExpeditionPlan(
    this.check, {
    this.distanceM = 0,
    this.mpCost = 0,
    this.oneWay = Duration.zero,
    this.followsRoads = false,
    this.routeReady = true,
    this.petUid,
  });

  /// 보낼 펫 (정령이면 null)
  final String? petUid;

  final ExpeditionCheck check;

  /// 길을 따라가는지 (아니면 직선으로 날아간다)
  final bool followsRoads;

  /// 길찾기가 끝났는지 (끝나기 전에는 직선 거리로 미리 보여 준다)
  final bool routeReady;
  final double distanceM;
  final int mpCost;

  /// 한쪽 길 시간 (돌아오기까지는 두 배)
  final Duration oneWay;
}

/// 원정 MP를 채울 마나 물약 하나
class ManaOption {
  const ManaOption({
    required this.name,
    required this.count,
    required this.perBottle,
    required this.bottles,
    this.item,
    this.key,
  });

  final String name;

  /// 가방에 있는 수
  final int count;

  /// 한 병에 차는 MP
  final int perBottle;

  /// 모자란 MP를 채우려면 마셔야 하는 병 수
  final int bottles;

  /// 잡화상 물약 (또는 공방 물약 [key])
  final ShopItem? item;
  final String? key;
}

/// 채집할 수 있는지
enum HarvestCheck { ok, far, empty, moving, noTool, passenger }

/// 한 번만 주는 선물 . 저장 이름이라 바꾸지 않는다
class Gift {
  Gift._();

  /// 대장간 첫 무기 무료 (Lv.3)
  static const firstWeapon = 'firstWeapon';

  /// 채집 도구 한 벌 (대장간 무료 칸 · 기존 사용자 우편, 둘 중 하나만)
  static const firstTools = 'firstTools';
}
