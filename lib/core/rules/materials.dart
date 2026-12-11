import 'element_rules.dart';
import 'dart:math' as math;

import 'field_monster_rules.dart';
import 'monsters.dart';
import 'place_grid.dart';

/// 몬스터가 떨어뜨리거나 잡화상에서 사는 재료 (대장간 제작에 쓴다).
/// 이름은 저장된 기록의 키라 바꾸지 않는다.
enum MaterialId {
  slimeJelly,
  slimeCore,
  ratHide,
  glossyFur,
  batWing,
  batFang,
  butterflyDust,
  sleepPowder,
  wardenShard,
  labyrinthCore,
  ironShard,
  twig,
  poisonGland,
  rabbitMeat,
  smallHorn,
  goldenRabbitFur,
  boarMeat,
  toughHide,
  smallTusk,
  fireJelly,
  fireCore,
  waterJelly,
  waterCore,
  windJelly,
  windCore,
  mudJelly,
  earthCore,
  lightJelly,
  lightCore,
  darkJelly,
  shadowCore,
  herb,
  // 던전 재료 · 가공 재료
  labyrinthStone,
  runeStone,
  ironIngot,
  hardWood,
  tannedLeather,
  herbExtract,
  essence,
  glowFireCore,
  glowWaterCore,
  glowWindCore,
  glowEarthCore,
  glowLightCore,
  glowShadowCore,
  // 새 속성 슬라임
  iceJelly,
  iceCore,
  thunderJelly,
  thunderCore,
  metalJelly,
  metalCore,
  poisonJelly,
  poisonCore,
  glowIceCore,
  glowThunderCore,
  glowMetalCore,
  glowPoisonCore,
  // 채집 귀한 재료
  dewHerb,
  manaOre,
  sturdyKnot,
  riverPearl,
  // 속성 마석 (공방 전용: 속성 물약 재료)
  stoneFire,
  stoneWater,
  stoneWind,
  stoneEarth,
  stoneLight,
  stoneDark,
  stoneIce,
  stoneThunder,
  stoneMetal,
  stonePoison,
  // 보스 전용 재료 · 보스 장비 조각
  bossWardenHeart,
  bossKingOrb,
  bossFrostFang,
  bossTreantHeart,
  bossQueenWing,
  bossThunderFeather,
  bossShard,
  // 채집 2: 버섯 · 꽃 · 보석 · 유물
  shadeMushroom,
  poisonMushroom,
  moonMushroom,
  springPetal,
  summerPetal,
  autumnPetal,
  winterPetal,
  sunPollen,
  breezeBloom,
  roughGem,
  gemFire,
  gemWater,
  gemWind,
  gemEarth,
  gemLight,
  gemDark,
  gemIce,
  gemThunder,
  gemMetal,
  gemPoison,
  ancientShard,
  relicSeal,
  // 약초밭 씨앗 (흔한 · 보통 · 보통 · 귀한)
  herbSeed,
  flowerSeed,
  sporeSeed,
  glowSeed,
  // 하이랜드: 하늘 깃털 · 하늘 돌 조각 · 섬 결정 다섯
  skyFeather,
  skyStone,
  cloudCrystal,
  stormCore,
  sunDew,
  frostCrystal,
  fallsPearl,
  // 잿빛 빈 갑주 조각 (지역 무기 「관문의 빛 창」 재료)
  hollowPlate,
  // 파티 보스 재료 (대장간 「동행」 세트)
  golemCore,
  hydraScale,
  wyvernClaw,
  krakenPearl,
  // 3막 지역 2~5: 별가루 · 등불 보스 조각 (지역 무기 재료)
  stardust,
  cartWheel,
  elderBark,
  captainCrest,
  undyingEmber,
  // 길드 레이드 재료
  giantLight,
  ancientScale,
  lichRelic,
  tortoiseShell,
  // 영지 특산물 (길드 창고에서 받음)
  lightRelic,
  metalOre,
  earthWood,
  darkCrystal,
  fireStone,
  // 이세계 약초 (herb = 엘라린 잎 그대로)
  gortRoot,
  silvaFern,
  mireaGrass,
  zephiraLeaf,
  noctiGrass,
  mandragora,
  // 펫을 한 번 더 진화시키는 돌
  evoStone,
  // 낡은 책장 (보통 스킬북 20장) · 희귀 스킬북 조각 (책마다 10장)
  oldPage,
  shardMeteor,
  shardGuardOath,
  shardShadowStep,
  shardLuckyHand,
  shardWindRide,
  shardEarthBreath,
  // 막마다 광석 · 주괴 · 드문 광석
  silverOre,
  silverIngot,
  darkIronOre,
  darkIronIngot,
  mithrilOre,
  mithrilIngot,
  goldOre,
  starIron,
  // 희귀 스킬북 (조각 10장으로 만든 책 · 사고팔 수 있음 · 읽으면 배움 / 단계 +1)
  rareBookMeteor,
  rareBookGuardOath,
  rareBookShadowStep,
  rareBookLuckyHand,
  rareBookWindRide,
  rareBookEarthBreath,
  // 묶음 115 전리품 재료 (새 몬스터 일곱 종이 하나씩 · 사냥 장비 재료)
  toadHide,
  lanternWick,
  owlFeather,
  crabShell,
  crystalShard,
  stormFeather,
  yetiFur,
}

class MaterialInfo {
  const MaterialInfo(this.id, this.name, this.description,
      {this.rare = false, this.price, this.processed = false, this.image});

  /// 그림 이름이 mat_<이름> 이 아닐 때 (씨앗: seed_○○)
  final String? image;

  /// 판매 값을 따로 정한 재료 (가공 재료)
  final int? price;

  /// 가공해서 만든 재료 (대장간·공방)
  final bool processed;

  final MaterialId id;
  final String name;
  final String description;

  /// 귀한 재료: 제작할 때 하나 더 넣으면 좋은 등급이 잘 나온다
  final bool rare;

  /// assets/images/<asset>.png (그림이 없으면 아이콘으로 대신)
  String get asset => 'assets/images/${image ?? 'mat_${id.name}'}.webp';
}

/// 지갑의 키: 마석·금화 (재료는 [MaterialId] 이름)
class Wallet {
  Wallet._();
  static const manaStone = 'manaStone';
  static const gold = 'gold';

  /// 수식어·속성 몬스터로 더 받은 경험치 (11-11)
  static const exp = 'exp';
}

class Materials {
  Materials._();

  static const List<MaterialInfo> all = [
    MaterialInfo(MaterialId.slimeJelly, '슬라임 젤리', '말랑한 젤리. 장갑·장화를 만들 때 써요.'),
    MaterialInfo(MaterialId.slimeCore, '슬라임 코어', '슬라임 속의 단단한 구슬.', rare: true),
    MaterialInfo(MaterialId.ratHide, '쥐 가죽', '질긴 가죽. 가죽 장비의 기본 재료예요.'),
    MaterialInfo(MaterialId.glossyFur, '윤기 나는 쥐털', '반들반들 빛나는 털.', rare: true),
    MaterialInfo(MaterialId.batWing, '박쥐 날개', '얇고 가벼운 날개. 갑옷·목걸이에 써요.'),
    MaterialInfo(MaterialId.batFang, '박쥐 송곳니', '뾰족한 송곳니.', rare: true),
    MaterialInfo(MaterialId.butterflyDust, '나비 비늘가루', '반짝이는 가루. 지팡이에 써요.'),
    MaterialInfo(MaterialId.sleepPowder, '잠의 가루', '맡으면 졸음이 오는 가루.', rare: true),
    MaterialInfo(MaterialId.wardenShard, '문지기의 돌조각', '미궁 문지기의 몸에서 떨어진 돌.'),
    MaterialInfo(MaterialId.labyrinthCore, '미궁 핵', '미궁의 힘이 뭉친 결정.', rare: true),
    MaterialInfo(MaterialId.ironShard, '철 조각', '무기를 만들 때 써요. 잡화상에서 팔아요.'),
    MaterialInfo(MaterialId.twig, '나뭇가지', '지팡이를 만들 때 써요. 잡화상에서 팔아요.'),
    MaterialInfo(MaterialId.poisonGland, '독샘', '독을 품은 몬스터에게서 나와요.', rare: true),
    MaterialInfo(MaterialId.rabbitMeat, '토끼 고기', '혼래빗 고기. 나중에 요리에 써요.'),
    MaterialInfo(MaterialId.smallHorn, '작은 뿔', '혼래빗의 뿔. 뿔 단검을 만들어요.'),
    MaterialInfo(MaterialId.goldenRabbitFur, '황금빛 토끼털', '금빛으로 반짝이는 털.', rare: true),
    MaterialInfo(MaterialId.boarMeat, '멧돼지 고기', '아기 와일드 보어 고기. 나중에 요리에 써요.'),
    MaterialInfo(MaterialId.toughHide, '질긴 가죽', '멧돼지의 두꺼운 가죽. 갑옷에 좋아요.'),
    MaterialInfo(MaterialId.smallTusk, '작은 엄니', '멧돼지의 엄니.', rare: true),
    MaterialInfo(MaterialId.fireJelly, '불꽃 젤리', '따끈한 젤리. 모아 두는 재료예요.'),
    MaterialInfo(MaterialId.fireCore, '불꽃 코어', '불꽃 슬라임의 코어.', rare: true),
    MaterialInfo(MaterialId.waterJelly, '물 젤리', '촉촉한 젤리. 모아 두는 재료예요.'),
    MaterialInfo(MaterialId.waterCore, '물방울 코어', '물 슬라임의 코어.', rare: true),
    MaterialInfo(MaterialId.windJelly, '바람 젤리', '가벼운 젤리. 모아 두는 재료예요.'),
    MaterialInfo(MaterialId.windCore, '바람 코어', '바람 슬라임의 코어.', rare: true),
    MaterialInfo(MaterialId.mudJelly, '진흙 젤리', '묵직한 젤리. 모아 두는 재료예요.'),
    MaterialInfo(MaterialId.earthCore, '대지 코어', '대지 슬라임의 코어.', rare: true),
    MaterialInfo(MaterialId.lightJelly, '빛 젤리', '반짝이는 젤리. 모아 두는 재료예요.'),
    MaterialInfo(MaterialId.lightCore, '빛의 코어', '빛 슬라임의 코어.', rare: true),
    MaterialInfo(MaterialId.darkJelly, '어둠 젤리', '그림자 같은 젤리. 모아 두는 재료예요.'),
    MaterialInfo(MaterialId.shadowCore, '그림자 코어', '어둠 슬라임의 코어.', rare: true),
    // 「약초」는 이세계 약초 7종 (저장 키 herb 는 그대로 엘라린 잎)
    MaterialInfo(MaterialId.herb, '엘라린 잎', '흰 꽃이 피는 부드러운 잎. 상처에 붙이면 금방 아물어요.'),
    MaterialInfo(MaterialId.gortRoot, '고르트 뿌리', '쓰디쓴 붉은 뿌리. 독을 빼는 데 그만이에요.'),
    MaterialInfo(MaterialId.silvaFern, '실바 고사리', '잎맥에 금빛이 도는 숲 고사리. 먹으면 힘이 솟아요.'),
    MaterialInfo(MaterialId.mireaGrass, '미레아 풀', '끝에 물방울이 맺히는 물빛 풀. 마력이 맑아져요.'),
    MaterialInfo(MaterialId.zephiraLeaf, '제피라 잎', '깃털처럼 가벼운 잎. 바람을 타고 날아다녀요.'),
    MaterialInfo(MaterialId.noctiGrass, '녹티 풀', '밤에만 은빛 별무늬가 떠오르는 풀.'),
    MaterialInfo(MaterialId.mandragora, '만드라고라 뿌리', '잠든 아이처럼 생긴 귀한 뿌리. 깨우지 않게 살살 캐세요.', rare: true),
    MaterialInfo(MaterialId.evoStone, '진화의 돌', '펫을 한 번 더 진화시키는 무지개빛 돌. 3막 보스와 하이랜드 수호자가 남겨요.',
        rare: true, price: 400),
    MaterialInfo(MaterialId.labyrinthStone, '미궁 석재',
        '던전에서만 나오는 단단한 돌. 가마솥과 상급 장비에 써요.'),
    MaterialInfo(MaterialId.runeStone, '빛바랜 룬석',
        '던전 깊은 곳의 룬이 새겨진 돌. 상급 장비·물약 재료예요.',
        rare: true),
    MaterialInfo(MaterialId.ironIngot, '철 주괴', '철 조각 3개를 녹여 만든 주괴. 다음 장비 재료예요.',
        price: 20, processed: true),
    MaterialInfo(MaterialId.hardWood, '단단한 목재', '나뭇가지 4개를 다듬은 목재. 다음 장비 재료예요.',
        price: 20, processed: true),
    MaterialInfo(MaterialId.tannedLeather, '무두질한 가죽',
        '가죽을 무두질해 부드럽게 만든 것. 다음 장비 재료예요.',
        price: 20, processed: true),
    MaterialInfo(MaterialId.herbExtract, '약초 진액', '약초 5개를 달인 진액. 상급 물약 재료예요.',
        price: 30, processed: true),
    MaterialInfo(MaterialId.essence, '정제 에센스', '젤리 5개에서 뽑은 맑은 에센스. 상급 물약 재료예요.',
        price: 30, processed: true),
    MaterialInfo(MaterialId.glowFireCore, '빛나는 불꽃 코어', '불꽃 코어 3개를 합친 것. 대장간에서 장비에 속성을 입힐 때 써요.',
        rare: true, price: 80, processed: true),
    MaterialInfo(MaterialId.glowWaterCore, '빛나는 물방울 코어', '물방울 코어 3개를 합친 것. 대장간에서 장비에 속성을 입힐 때 써요.',
        rare: true, price: 80, processed: true),
    MaterialInfo(MaterialId.glowWindCore, '빛나는 바람 코어', '바람 코어 3개를 합친 것. 대장간에서 장비에 속성을 입힐 때 써요.',
        rare: true, price: 80, processed: true),
    MaterialInfo(MaterialId.glowEarthCore, '빛나는 대지 코어', '대지 코어 3개를 합친 것. 대장간에서 장비에 속성을 입힐 때 써요.',
        rare: true, price: 80, processed: true),
    MaterialInfo(MaterialId.glowLightCore, '빛나는 빛의 코어', '빛의 코어 3개를 합친 것. 대장간에서 장비에 속성을 입힐 때 써요.',
        rare: true, price: 80, processed: true),
    MaterialInfo(MaterialId.glowShadowCore, '빛나는 그림자 코어', '그림자 코어 3개를 합친 것. 대장간에서 장비에 속성을 입힐 때 써요.',
        rare: true, price: 80, processed: true),
    MaterialInfo(MaterialId.iceJelly, '얼음 젤리', '차가운 젤리. 모아 두는 재료예요.'),
    MaterialInfo(MaterialId.iceCore, '얼음 코어', '얼음 슬라임의 코어.', rare: true),
    MaterialInfo(MaterialId.thunderJelly, '번개 젤리', '찌릿한 젤리. 모아 두는 재료예요.'),
    MaterialInfo(MaterialId.thunderCore, '번개 코어', '번개 슬라임의 코어.', rare: true),
    MaterialInfo(MaterialId.metalJelly, '금속 젤리', '묵직한 은빛 젤리. 모아 두는 재료예요.'),
    MaterialInfo(MaterialId.metalCore, '금속 코어', '금속 슬라임의 코어.', rare: true),
    MaterialInfo(MaterialId.poisonJelly, '독 젤리', '보랏빛이 도는 젤리. 모아 두는 재료예요.'),
    MaterialInfo(MaterialId.poisonCore, '독 코어', '독 슬라임의 코어.', rare: true),
    MaterialInfo(MaterialId.glowIceCore, '빛나는 얼음 코어', '얼음 코어 3개를 합친 것. 대장간에서 장비에 속성을 입힐 때 써요.',
        rare: true, price: 80, processed: true),
    MaterialInfo(MaterialId.glowThunderCore, '빛나는 번개 코어', '번개 코어 3개를 합친 것. 대장간에서 장비에 속성을 입힐 때 써요.',
        rare: true, price: 80, processed: true),
    MaterialInfo(MaterialId.glowMetalCore, '빛나는 금속 코어', '금속 코어 3개를 합친 것. 대장간에서 장비에 속성을 입힐 때 써요.',
        rare: true, price: 80, processed: true),
    MaterialInfo(MaterialId.glowPoisonCore, '빛나는 독 코어', '독 코어 3개를 합친 것. 대장간에서 장비에 속성을 입힐 때 써요.',
        rare: true, price: 80, processed: true),
    // 채집 귀한 재료
    MaterialInfo(MaterialId.dewHerb, '이슬 맺힌 약초',
        '새벽 이슬을 머금은 약초. 공방에서 약초 진액 2개로 가공해요.', rare: true),
    MaterialInfo(MaterialId.manaOre, '마력 광석',
        '마력이 스민 광석. 대장간에서 철 주괴 2개로 가공해요.', rare: true),
    MaterialInfo(MaterialId.sturdyKnot, '튼튼한 옹이',
        '오래된 나무의 단단한 옹이. 대장간에서 단단한 목재 2개로 가공해요.', rare: true),
    MaterialInfo(MaterialId.riverPearl, '강의 진주',
        '물가에서 건진 작은 진주. 공방에서 정제 에센스 2개로 가공해요.', rare: true),
    // 보스 전용 재료
    MaterialInfo(MaterialId.bossWardenHeart, '문지기의 심장', '미궁 문지기를 쓰러뜨리면 나와요. 돌처럼 단단하게 뛰는 심장.', rare: true, price: 100),
    MaterialInfo(MaterialId.bossKingOrb, '왕의 불꽃 구슬', '불꽃 슬라임 왕을 쓰러뜨리면 나와요. 꺼지지 않는 불꽃이 담겼어요.', rare: true, price: 100),
    MaterialInfo(MaterialId.bossFrostFang, '서리 송곳니', '서리 늑대왕을 쓰러뜨리면 나와요. 만지면 손끝이 시려요.', rare: true, price: 100),
    MaterialInfo(MaterialId.bossTreantHeart, '고목의 심재', '숲의 고목 정령을 달래면 나와요. 천 년의 나이테가 새겨졌어요.', rare: true, price: 100),
    MaterialInfo(MaterialId.bossQueenWing, '여왕의 밤날개', '그림자 박쥐 여왕을 쓰러뜨리면 나와요. 빛을 삼키는 날개.', rare: true, price: 100),
    MaterialInfo(MaterialId.bossThunderFeather, '천둥 깃털', '천둥 그리폰을 쓰러뜨리면 나와요. 찌릿찌릿 번개가 흘러요.', rare: true, price: 100),
    MaterialInfo(MaterialId.bossShard, '보스 장비 조각', '던전 보스가 가끔 떨어뜨려요. 대장간 「보스 장비」에서 써요.', rare: true, price: 100),
    // 채집 2
    MaterialInfo(MaterialId.shadeMushroom, '그늘버섯', '숲 그늘에서 자라는 보랏빛 버섯. 어둠의 기운이 조금 있어요.'),
    MaterialInfo(MaterialId.poisonMushroom, '독버섯', '알록달록한 독버섯. 맨손으로 만지면 안 돼요.'),
    MaterialInfo(MaterialId.moonMushroom, '달빛 버섯', '밤에 은은하게 빛나는 귀한 버섯.', rare: true),
    MaterialInfo(MaterialId.springPetal, '벚꽃잎', '봄 꽃밭에서 모은 분홍 꽃잎. 물약에 향을 더해요.'),
    MaterialInfo(MaterialId.summerPetal, '해바라기 꽃잎', '여름 햇살을 머금은 노란 꽃잎.'),
    MaterialInfo(MaterialId.autumnPetal, '코스모스 꽃잎', '가을바람에 흔들리던 꽃잎.'),
    MaterialInfo(MaterialId.winterPetal, '동백 꽃잎', '추위 속에서 핀 붉은 꽃잎.'),
    MaterialInfo(MaterialId.sunPollen, '햇살 꽃가루', '빛의 기운이 담긴 금빛 꽃가루.', rare: true),
    MaterialInfo(MaterialId.breezeBloom, '바람꽃', '바람의 기운이 담긴 하얀 꽃.', rare: true),
    MaterialInfo(MaterialId.roughGem, '원석 조각', '보석 광맥에서 캔 다듬지 않은 원석.'),
    MaterialInfo(MaterialId.gemFire, '불꽃 보석', '불의 기운이 담긴 붉은 보석. 장비·장신구 재료.', rare: true),
    MaterialInfo(MaterialId.gemWater, '물결 보석', '물의 기운이 담긴 푸른 보석.', rare: true),
    MaterialInfo(MaterialId.gemWind, '바람 보석', '바람의 기운이 담긴 연두 보석.', rare: true),
    MaterialInfo(MaterialId.gemEarth, '대지 보석', '대지의 기운이 담긴 황토빛 보석.', rare: true),
    MaterialInfo(MaterialId.gemLight, '빛 보석', '빛의 기운이 담긴 금빛 보석.', rare: true),
    MaterialInfo(MaterialId.gemDark, '어둠 보석', '어둠의 기운이 담긴 보랏빛 보석.', rare: true),
    MaterialInfo(MaterialId.gemIce, '서리 보석', '얼음의 기운이 담긴 하늘빛 보석.', rare: true),
    MaterialInfo(MaterialId.gemThunder, '번개 보석', '번개의 기운이 담긴 노란 보석.', rare: true),
    MaterialInfo(MaterialId.gemMetal, '강철 보석', '금속의 기운이 담긴 은빛 보석.', rare: true),
    MaterialInfo(MaterialId.gemPoison, '독 보석', '독의 기운이 담긴 초록 보석.', rare: true),
    MaterialInfo(MaterialId.ancientShard, '옛 토기 조각', '고대 유물 자리에서 붓으로 털어 낸 토기 조각.'),
    MaterialInfo(MaterialId.relicSeal, '고대 인장', '오래전 이세계의 문양이 새겨진 인장.', rare: true, price: 120),
    // 약초밭 씨앗 (약초밭에 심으면 걸음으로 자라요)
    MaterialInfo(MaterialId.herbSeed, '약초 씨앗', '약초밭에 심어 두면 시간이 지나며 자라 약초가 돼요.',
        price: 8, image: 'seed_herb'),
    MaterialInfo(MaterialId.flowerSeed, '꽃 씨앗', '약초밭에 심어 두면 시간이 지나며 자라 그 계절 꽃잎이 돼요.',
        price: 12, image: 'seed_flower'),
    MaterialInfo(MaterialId.sporeSeed, '버섯 포자', '약초밭에 심어 두면 시간이 지나며 자라 그늘버섯이 돼요.',
        price: 12, image: 'seed_flower'),
    MaterialInfo(MaterialId.glowSeed, '빛나는 씨앗', '저쪽 숲에서 온 귀한 씨앗. 오래 걸으면 햇살 꽃가루가 돼요.',
        price: 40, image: 'seed_glow'),
    // 하이랜드
    MaterialInfo(MaterialId.skyFeather, '하늘 깃털',
        '하늘에 뜬 섬에 오를 때 하나 써요. 걷다 보면 바람에 실려 와요.',
        price: 10, image: 'item_skyFeather'),
    MaterialInfo(MaterialId.skyStone, '하늘 돌 조각',
        '하이랜드 석상에서 떨어진 하얀 돌. 하이랜드 수호 기사 장비에 써요.',
        price: 15),
    MaterialInfo(MaterialId.cloudCrystal, '구름 결정', '구름 초원의 수호자가 나눠 준 결정.',
        rare: true, price: 80),
    MaterialInfo(MaterialId.stormCore, '뇌운 핵', '뇌운 봉우리의 수호자가 나눠 준 번개 구슬.',
        rare: true, price: 80),
    MaterialInfo(MaterialId.sunDew, '햇살 이슬', '햇살 정원의 수호자가 나눠 준 금빛 이슬.',
        rare: true, price: 80),
    MaterialInfo(MaterialId.frostCrystal, '서리 결정', '서리 성채의 수호자가 나눠 준 얼음 결정.',
        rare: true, price: 80),
    MaterialInfo(MaterialId.fallsPearl, '폭포 진주', '폭포 계곡의 수호자가 나눠 준 맑은 진주.',
        rare: true, price: 80),
    MaterialInfo(MaterialId.hollowPlate, '빈 갑주 조각',
        '잿빛 빈 갑주가 무너질 때 남은 갑옷 조각. 대장간에서 「관문의 빛 창」을 만들 때 써요.',
        rare: true, price: 60),
    // 파티 보스 재료
    MaterialInfo(MaterialId.golemCore, '골렘의 심장돌',
        '거대 골렘 가슴에서 빛나던 돌. 대장간 「동행」 세트에 써요.', rare: true, price: 60),
    MaterialInfo(MaterialId.hydraScale, '히드라 비늘',
        '물빛으로 반짝이는 단단한 비늘. 대장간 「동행」 세트에 써요.', rare: true, price: 60),
    MaterialInfo(MaterialId.wyvernClaw, '와이번 발톱',
        '잿빛이 걷힌 날카로운 발톱. 대장간 「동행」 세트에 써요.', rare: true, price: 60),
    MaterialInfo(MaterialId.krakenPearl, '크라켄 진주',
        '깊은 바다빛을 머금은 큰 진주. 대장간 「동행」 세트에 써요.', rare: true, price: 60),
    // 3막 지역 2~5
    MaterialInfo(MaterialId.stardust, '별가루',
        '셀레니아 골짜기에서 빛나던 가루. 등불을 켜면 다시 반짝이기 시작해요. 「장터의 저울 도끼」에 써요.',
        rare: true, price: 50),
    MaterialInfo(MaterialId.cartWheel, '잿빛 수레바퀴',
        '잿빛 수레 괴물이 무너질 때 남은 바퀴. 대장간에서 「장터의 저울 도끼」를 만들 때 써요.',
        rare: true, price: 60),
    MaterialInfo(MaterialId.elderBark, '잿빛 고목 껍질',
        '잿빛이 빠져나간 고목 껍질. 대장간에서 「숲지기의 덩굴 지팡이」를 만들 때 써요.',
        rare: true, price: 60),
    MaterialInfo(MaterialId.captainCrest, '근위대장의 휘장',
        '잿빛 근위대장이 남긴 휘장. 대장간에서 「근위의 달그림자 검」을 만들 때 써요.',
        rare: true, price: 60),
    MaterialInfo(MaterialId.undyingEmber, '꺼지지 않는 불씨',
        '여명의 근원에서 주운 불씨. 대장간에서 「여명의 불꽃 활」을 만들 때 써요.',
        rare: true, price: 60),
    // 길드 레이드
    MaterialInfo(MaterialId.giantLight, '거인의 빛 조각',
        '빛을 먹는 거인이 흩어질 때 남은 빛. 길드 상점 「등불 수호단」에 써요.', rare: true, price: 70),
    MaterialInfo(MaterialId.ancientScale, '고룡의 비늘',
        '고대 드래곤의 뜨거운 비늘. 길드 상점 「등불 수호단」에 써요.', rare: true, price: 70),
    MaterialInfo(MaterialId.lichRelic, '리치의 성물 조각',
        '리치 왕의 왕관에서 떨어진 조각. 길드 상점 「등불 수호단」에 써요.', rare: true, price: 70),
    MaterialInfo(MaterialId.tortoiseShell, '거북 등딱지 조각',
        '대지의 거북 등에서 떨어진 단단한 조각. 길드 상점 「등불 수호단」에 써요.', rare: true, price: 70),
    // 속성 마석: 공방에서 마석 3 + 그 속성 코어 1로 정제
    MaterialInfo(MaterialId.stoneFire, '불꽃의 마석', '공방에서 속성 물약을 만들 때 써요. (마석 정제로 만들어요)',
        rare: true, price: 60, processed: true),
    MaterialInfo(MaterialId.stoneWater, '물의 마석', '공방에서 속성 물약을 만들 때 써요. (마석 정제로 만들어요)',
        rare: true, price: 60, processed: true),
    MaterialInfo(MaterialId.stoneWind, '바람의 마석', '공방에서 속성 물약을 만들 때 써요. (마석 정제로 만들어요)',
        rare: true, price: 60, processed: true),
    MaterialInfo(MaterialId.stoneEarth, '대지의 마석', '공방에서 속성 물약을 만들 때 써요. (마석 정제로 만들어요)',
        rare: true, price: 60, processed: true),
    MaterialInfo(MaterialId.stoneLight, '빛의 마석', '공방에서 속성 물약을 만들 때 써요. (마석 정제로 만들어요)',
        rare: true, price: 60, processed: true),
    MaterialInfo(MaterialId.stoneDark, '어둠의 마석', '공방에서 속성 물약을 만들 때 써요. (마석 정제로 만들어요)',
        rare: true, price: 60, processed: true),
    MaterialInfo(MaterialId.stoneIce, '얼음의 마석', '공방에서 속성 물약을 만들 때 써요. (마석 정제로 만들어요)',
        rare: true, price: 60, processed: true),
    MaterialInfo(MaterialId.stoneThunder, '번개의 마석', '공방에서 속성 물약을 만들 때 써요. (마석 정제로 만들어요)',
        rare: true, price: 60, processed: true),
    MaterialInfo(MaterialId.stoneMetal, '금속의 마석', '공방에서 속성 물약을 만들 때 써요. (마석 정제로 만들어요)',
        rare: true, price: 60, processed: true),
    MaterialInfo(MaterialId.stonePoison, '독의 마석', '공방에서 속성 물약을 만들 때 써요. (마석 정제로 만들어요)',
        rare: true, price: 60, processed: true),
    // 스킬북 책장 · 조각
    MaterialInfo(MaterialId.oldPage, '낡은 책장', '누렇게 바랜 책장. 20장을 모으면 길드 조합에서 보통 스킬북 한 권으로 바꿀 수 있어요.',
        price: 15),
    MaterialInfo(MaterialId.shardMeteor, '유성 베기 조각', '타다 남은 책장 조각. 10장을 모으면 희귀 스킬북 「유성 베기」가 돼요.',
        rare: true, price: 60),
    MaterialInfo(MaterialId.shardGuardOath, '수호의 맹세 조각', '맹세가 적힌 책장 조각. 10장을 모으면 희귀 스킬북 「수호의 맹세」가 돼요.',
        rare: true, price: 60),
    MaterialInfo(MaterialId.shardShadowStep, '그림자 걸음 조각', '밤에만 글씨가 보이는 책장 조각. 10장을 모으면 희귀 스킬북 「그림자 걸음」이 돼요.',
        rare: true, price: 60),
    MaterialInfo(MaterialId.shardLuckyHand, '행운의 손 조각', '네잎 무늬가 찍힌 책장 조각. 10장을 모으면 희귀 스킬북 「행운의 손」이 돼요.',
        rare: true, price: 60),
    MaterialInfo(MaterialId.shardWindRide, '바람 타기 조각', '구름 냄새가 나는 책장 조각. 10장을 모으면 희귀 스킬북 「바람 타기」가 돼요.',
        rare: true, price: 60),
    MaterialInfo(MaterialId.shardEarthBreath, '대지의 숨결 조각', '흙 내음이 밴 책장 조각. 10장을 모으면 희귀 스킬북 「대지의 숨결」이 돼요.',
        rare: true, price: 60),
    // 막마다 광석 · 주괴
    MaterialInfo(MaterialId.silverOre, '은 광석', '2막 땅의 광석 바위에서 나는 은빛 광석. 대장간에서 은 주괴로 녹여요.', price: 8),
    MaterialInfo(MaterialId.silverIngot, '은 주괴', '은 광석 3개를 녹여 만든 주괴. 은 곡괭이와 장비 강화에 써요.',
        price: 32, processed: true),
    MaterialInfo(MaterialId.darkIronOre, '흑철 광석', '3막 땅의 광석 바위에서 나는 검고 무거운 광석. 대장간에서 흑철 주괴로 녹여요.',
        price: 12),
    MaterialInfo(MaterialId.darkIronIngot, '흑철 주괴', '흑철 광석 3개를 녹여 만든 주괴. 3막 장비 제작과 강화에 써요.',
        price: 45, processed: true),
    MaterialInfo(MaterialId.mithrilOre, '미스릴 광석', '깊은 땅의 광석 바위에서 드물게 나는 푸른 광석. 대장간에서 미스릴 주괴로 녹여요.',
        rare: true, price: 30),
    MaterialInfo(MaterialId.mithrilIngot, '미스릴 주괴', '미스릴 광석 3개를 녹여 만든 주괴. 미스릴 곡괭이와 가장 높은 장비에 써요.',
        rare: true, price: 110, processed: true),
    MaterialInfo(MaterialId.goldOre, '금 광석', '광석 바위에서 가끔 나는 금빛 광석. 잡화상에 비싸게 팔 수 있어요.',
        rare: true, price: 90),
    MaterialInfo(MaterialId.starIron, '별철 조각', '하늘에서 떨어진 별의 쇠. 아주 드물고, 잡화상에서 아주 비싸게 쳐줘요.',
        rare: true, price: 400),
    // 희귀 스킬북 (값 = 잡화상 파는 값, 거래소 기준 값은 [MarketRules.rareBookBase])
    MaterialInfo(MaterialId.rareBookMeteor, '희귀 스킬북 · 유성 베기', '읽으면 「유성 베기」를 배워요. 이미 배웠으면 그 스킬이 한 단계 올라요 (5단계까지).',
        rare: true, price: 1500, image: 'skill_bookMeteor'),
    MaterialInfo(MaterialId.rareBookGuardOath, '희귀 스킬북 · 수호의 맹세', '읽으면 「수호의 맹세」를 배워요. 이미 배웠으면 그 스킬이 한 단계 올라요 (5단계까지).',
        rare: true, price: 1500, image: 'skill_bookGuardOath'),
    MaterialInfo(MaterialId.rareBookShadowStep, '희귀 스킬북 · 그림자 걸음', '읽으면 「그림자 걸음」을 배워요. 이미 배웠으면 그 스킬이 한 단계 올라요 (5단계까지).',
        rare: true, price: 1300, image: 'skill_bookShadowStep'),
    MaterialInfo(MaterialId.rareBookLuckyHand, '희귀 스킬북 · 행운의 손', '읽으면 「행운의 손」을 배워요. 이미 배웠으면 그 스킬이 한 단계 올라요 (5단계까지).',
        rare: true, price: 1600, image: 'skill_bookLuckyHand'),
    MaterialInfo(MaterialId.rareBookWindRide, '희귀 스킬북 · 바람 타기', '읽으면 「바람 타기」를 배워요. 이미 배웠으면 그 스킬이 한 단계 올라요 (5단계까지).',
        rare: true, price: 1200, image: 'skill_bookWindRide'),
    MaterialInfo(MaterialId.rareBookEarthBreath, '희귀 스킬북 · 대지의 숨결', '읽으면 「대지의 숨결」을 배워요. 이미 배웠으면 그 스킬이 한 단계 올라요 (5단계까지).',
        rare: true, price: 1200, image: 'skill_bookEarthBreath'),
    // 묶음 115 전리품 재료 (귀한 재료 · 파는 값은 그 몬스터의 귀한 코어와 같음)
    MaterialInfo(MaterialId.toadHide, '두꺼비 물갈퀴 가죽', '늪 두꺼비의 물갈퀴 가죽. 대장간에서 두꺼비 가죽 장갑을 만들어요.', rare: true),
    MaterialInfo(MaterialId.lanternWick, '꺼지지 않는 심지', '떠돌이 등불 속에서 타던 심지. 떠돌이 등불 고리의 재료예요.', rare: true),
    MaterialInfo(MaterialId.owlFeather, '밤 올빼미 깃', '소리 없이 나는 깃털. 올빼미 깃 두건의 재료예요.', rare: true),
    MaterialInfo(MaterialId.crabShell, '강게 등딱지', '큰집게 강게의 단단한 등딱지. 강게 등딱지 갑옷의 재료예요.', rare: true),
    MaterialInfo(MaterialId.crystalShard, '수정 조각', '수정 골렘에게서 떨어진 수정. 수정 건틀릿의 재료예요.', rare: true),
    MaterialInfo(MaterialId.stormFeather, '폭풍 깃털', '폭풍 매의 깃털. 폭풍 깃 장화의 재료예요.', rare: true),
    MaterialInfo(MaterialId.yetiFur, '예티 털가죽', '두껍고 따뜻한 예티의 털. 예티 털 망토의 재료예요.', rare: true),
    // 영지 특산물
    MaterialInfo(MaterialId.lightRelic, '성스러운 백합', '빛의 성당이 있는 영지에서 나는 특산물이에요. 거래소에 내놓을 수 있어요.', rare: true, price: 120),
    MaterialInfo(MaterialId.metalOre, '청동 광석', '드워프 광산이 있는 영지에서 나는 특산물이에요. 거래소에 내놓을 수 있어요.', rare: true, price: 120),
    MaterialInfo(MaterialId.earthWood, '엘프 고목 가지', '엘프 목재소가 있는 영지에서 나는 특산물이에요. 거래소에 내놓을 수 있어요.', rare: true, price: 120),
    MaterialInfo(MaterialId.darkCrystal, '안개 결정', '결정 우물이 있는 영지에서 나는 특산물이에요. 거래소에 내놓을 수 있어요.', rare: true, price: 120),
    MaterialInfo(MaterialId.fireStone, '용암석', '용암 용광로가 있는 영지에서 나는 특산물이에요. 거래소에 내놓을 수 있어요.', rare: true, price: 120),
  ];

  static MaterialInfo info(MaterialId id) => all.firstWhere((m) => m.id == id);

  /// 「약초」 묶음 (흔한 것부터 — 아무 약초나 쓸 때 이 순서로 빠짐)
  static const List<MaterialId> herbGroup = [
    MaterialId.herb,
    MaterialId.gortRoot,
    MaterialId.silvaFern,
    MaterialId.mireaGrass,
    MaterialId.zephiraLeaf,
    MaterialId.noctiGrass,
    MaterialId.mandragora,
  ];

  static bool isHerb(MaterialId m) => herbGroup.contains(m);

  /// 가방 · 재료 목록 순서: 약초 7종은 「약초」 자리에 함께
  static final List<MaterialId> displayOrder = [
    for (final m in MaterialId.values)
      if (m == MaterialId.herb) ...herbGroup else if (!isHerb(m)) m,
  ];

  /// 필요한 재료를 화면에 쓸 때: 약초(herb)는 「아무 약초」
  static String needName(MaterialId m) => m == MaterialId.herb ? '아무 약초' : info(m).name;

  /// 재료의 속성 (속성 젤리·코어). 없으면 null.
  static Element? elementOf(MaterialId m) => switch (m) {
        MaterialId.fireJelly || MaterialId.fireCore || MaterialId.glowFireCore || MaterialId.stoneFire => Element.fire,
        MaterialId.waterJelly || MaterialId.waterCore || MaterialId.glowWaterCore || MaterialId.stoneWater => Element.water,
        MaterialId.windJelly || MaterialId.windCore || MaterialId.glowWindCore || MaterialId.stoneWind => Element.wind,
        MaterialId.mudJelly || MaterialId.earthCore || MaterialId.glowEarthCore || MaterialId.stoneEarth => Element.earth,
        MaterialId.lightJelly || MaterialId.lightCore || MaterialId.glowLightCore || MaterialId.stoneLight => Element.light,
        MaterialId.darkJelly || MaterialId.shadowCore || MaterialId.glowShadowCore || MaterialId.stoneDark => Element.dark,
        MaterialId.iceJelly || MaterialId.iceCore || MaterialId.glowIceCore || MaterialId.stoneIce => Element.ice,
        MaterialId.thunderJelly || MaterialId.thunderCore || MaterialId.glowThunderCore || MaterialId.stoneThunder => Element.thunder,
        MaterialId.metalJelly || MaterialId.metalCore || MaterialId.glowMetalCore || MaterialId.stoneMetal => Element.metal,
        MaterialId.poisonJelly || MaterialId.poisonCore || MaterialId.glowPoisonCore || MaterialId.stonePoison => Element.poison,
        // 채집 2
        MaterialId.gemFire => Element.fire,
        MaterialId.gemWater => Element.water,
        MaterialId.gemWind || MaterialId.breezeBloom => Element.wind,
        MaterialId.gemEarth => Element.earth,
        MaterialId.gemLight || MaterialId.sunPollen => Element.light,
        MaterialId.gemDark || MaterialId.shadeMushroom || MaterialId.moonMushroom => Element.dark,
        MaterialId.gemIce => Element.ice,
        MaterialId.gemThunder => Element.thunder,
        MaterialId.gemMetal => Element.metal,
        MaterialId.gemPoison || MaterialId.poisonMushroom => Element.poison,
        _ => null,
      };

  /// 속성 마석
  /// 속성 보석
  static MaterialId elementGem(Element e) => switch (e) {
        Element.fire => MaterialId.gemFire,
        Element.water => MaterialId.gemWater,
        Element.wind => MaterialId.gemWind,
        Element.earth => MaterialId.gemEarth,
        Element.light => MaterialId.gemLight,
        Element.dark => MaterialId.gemDark,
        Element.ice => MaterialId.gemIce,
        Element.thunder => MaterialId.gemThunder,
        Element.metal => MaterialId.gemMetal,
        Element.poison => MaterialId.gemPoison,
      };

  static MaterialId elementStone(Element e) => switch (e) {
        Element.fire => MaterialId.stoneFire,
        Element.water => MaterialId.stoneWater,
        Element.wind => MaterialId.stoneWind,
        Element.earth => MaterialId.stoneEarth,
        Element.light => MaterialId.stoneLight,
        Element.dark => MaterialId.stoneDark,
        Element.ice => MaterialId.stoneIce,
        Element.thunder => MaterialId.stoneThunder,
        Element.metal => MaterialId.stoneMetal,
        Element.poison => MaterialId.stonePoison,
      };

  /// 속성 젤리
  static MaterialId elementJelly(Element e) => switch (e) {
        Element.fire => MaterialId.fireJelly,
        Element.water => MaterialId.waterJelly,
        Element.wind => MaterialId.windJelly,
        Element.earth => MaterialId.mudJelly,
        Element.light => MaterialId.lightJelly,
        Element.dark => MaterialId.darkJelly,
        Element.ice => MaterialId.iceJelly,
        Element.thunder => MaterialId.thunderJelly,
        Element.metal => MaterialId.metalJelly,
        Element.poison => MaterialId.poisonJelly,
      };

  /// 속성 코어 (슬라임의 귀한 재료)
  static MaterialId elementCore(Element e) => switch (e) {
        Element.fire => MaterialId.fireCore,
        Element.water => MaterialId.waterCore,
        Element.wind => MaterialId.windCore,
        Element.earth => MaterialId.earthCore,
        Element.light => MaterialId.lightCore,
        Element.dark => MaterialId.shadowCore,
        Element.ice => MaterialId.iceCore,
        Element.thunder => MaterialId.thunderCore,
        Element.metal => MaterialId.metalCore,
        Element.poison => MaterialId.poisonCore,
      };

  static MaterialId? byName(String name) {
    for (final m in MaterialId.values) {
      if (m.name == name) return m;
    }
    return null;
  }

  /// 귀한 재료 (제작에 더 넣을 수 있는 것)
  static List<MaterialId> get rares => [
        for (final m in all)
          if (m.rare) m.id,
      ];
}

/// 사냥 보상 (결과 화면에 보여 준다)
class HuntReward {
  const HuntReward({
    this.exp = 0,
    this.manaStones = 0,
    this.gold = 0,
    this.materials = const {},
  });

  final int exp;
  final int manaStones;
  final int gold;
  final Map<MaterialId, int> materials;

  bool get isEmpty =>
      exp == 0 && manaStones == 0 && gold == 0 && materials.isEmpty;


  /// 기록에 더할 지갑 변화 (마석은 규칙으로 계산하는 몫을 뺀 '추가'만)
  static Map<String, int> ledger(
      {int extraManaStones = 0, int gold = 0, Map<MaterialId, int>? materials}) {
    return {
      if (extraManaStones > 0) Wallet.manaStone: extraManaStones,
      if (gold > 0) Wallet.gold: gold,
      for (final e in (materials ?? const {}).entries)
        if (e.value > 0) e.key.name: e.value,
    };
  }
}

/// 몬스터가 떨어뜨리는 재료 (제안서 1장, 11-10 확정)
class LootRules {
  LootRules._();

  /// 귀한 재료가 나올 확률
  static const double rareChance = 0.10;

  /// 몬스터마다 재료(둘이면 반반 중 하나), 귀한 재료, 귀한 재료 확률
  static ({List<MaterialId> common, MaterialId rare, double chance}) dropsOf(
          MonsterId m) =>
      switch (m) {
        // 등불을 켠 지역 몬스터가 현실 지도에 나올 때 (그 지역 재료)
        MonsterId.orcMerc || MonsterId.koboldMiner || MonsterId.gargoyle || MonsterId.livingArmor =>
          (common: [MaterialId.ironShard], rare: MaterialId.stardust, chance: rareChance),
        MonsterId.treant || MonsterId.giantSpider || MonsterId.dryad || MonsterId.woodWolf =>
          (common: [MaterialId.twig, MaterialId.herb], rare: MaterialId.gemEarth, chance: rareChance),
        MonsterId.vampireBat || MonsterId.wraith || MonsterId.ghoul || MonsterId.cultZealot =>
          (common: [MaterialId.batWing], rare: MaterialId.gemDark, chance: rareChance),
        MonsterId.salamander || MonsterId.ifrit || MonsterId.koboldrake || MonsterId.cultFlamePriest =>
          (common: [MaterialId.fireJelly], rare: MaterialId.fireCore, chance: rareChance),
        // 3막 지역 1 몬스터가 지도에 나올 때 (그 몬스터에 어울리는 재료)
        MonsterId.goblinRaider =>
          (common: [MaterialId.toughHide, MaterialId.ironShard], rare: MaterialId.gemEarth, chance: rareChance),
        MonsterId.skeletonGuard =>
          (common: [MaterialId.ironShard], rare: MaterialId.gemDark, chance: rareChance),
        MonsterId.harpy =>
          (common: [MaterialId.windJelly], rare: MaterialId.windCore, chance: rareChance),
        MonsterId.ogre =>
          (common: [MaterialId.toughHide, MaterialId.boarMeat], rare: MaterialId.smallTusk, chance: rareChance),
        // Lv.50 지도 몬스터 (지금 재료 중 어울리는 것)
        MonsterId.doppelganger => (common: [MaterialId.darkJelly], rare: MaterialId.shadowCore, chance: rareChance * 1.5),
        MonsterId.arachne => (common: [MaterialId.poisonJelly], rare: MaterialId.poisonCore, chance: rareChance * 1.5),
        MonsterId.sphinx => (common: [MaterialId.fireJelly], rare: MaterialId.fireCore, chance: rareChance * 1.5),
        MonsterId.clockworkKnight =>
          (common: [MaterialId.ironShard, MaterialId.metalJelly], rare: MaterialId.metalCore, chance: rareChance * 1.5),
        MonsterId.centaur => (common: [MaterialId.twig, MaterialId.herb], rare: MaterialId.gemEarth, chance: rareChance * 1.5),
        MonsterId.owlbear => (common: [MaterialId.toughHide, MaterialId.twig], rare: MaterialId.gemEarth, chance: rareChance * 1.5),
        MonsterId.kelpie => (common: [MaterialId.waterJelly], rare: MaterialId.waterCore, chance: rareChance * 1.5),
        MonsterId.naga => (common: [MaterialId.waterJelly, MaterialId.iceJelly], rare: MaterialId.iceCore, chance: rareChance * 1.5),
        MonsterId.roc => (common: [MaterialId.fireJelly, MaterialId.windJelly], rare: MaterialId.stardust, chance: rareChance * 1.5),
        MonsterId.dullahan => (common: [MaterialId.darkJelly, MaterialId.ironShard], rare: MaterialId.gemDark, chance: rareChance * 1.5),
        MonsterId.werewolf => (common: [MaterialId.windJelly, MaterialId.ratHide], rare: MaterialId.windCore, chance: rareChance * 1.5),
        MonsterId.deathKnight => (common: [MaterialId.darkJelly, MaterialId.ironShard], rare: MaterialId.shadowCore, chance: rareChance * 1.5),
        MonsterId.basilisk => (common: [MaterialId.poisonJelly], rare: MaterialId.poisonCore, chance: 0.3),
        // 묶음 115 새 몬스터 (도감 부록 표 · 5단계는 귀한 재료 1.5배)
        MonsterId.frostWolf => (common: [MaterialId.iceJelly, MaterialId.ratHide], rare: MaterialId.iceCore, chance: rareChance),
        MonsterId.thunderHarpy => (common: [MaterialId.thunderJelly], rare: MaterialId.thunderCore, chance: rareChance),
        MonsterId.marshToad => (common: [MaterialId.waterJelly], rare: MaterialId.waterCore, chance: rareChance),
        MonsterId.wanderLantern => (common: [MaterialId.lightJelly], rare: MaterialId.lightCore, chance: rareChance),
        MonsterId.iceGargoyle => (common: [MaterialId.iceJelly, MaterialId.ironShard], rare: MaterialId.iceCore, chance: rareChance),
        MonsterId.bigClawCrab => (common: [MaterialId.waterJelly, MaterialId.toughHide], rare: MaterialId.waterCore, chance: rareChance),
        MonsterId.sparkLizard => (common: [MaterialId.thunderJelly], rare: MaterialId.thunderCore, chance: rareChance),
        MonsterId.frostOgre => (common: [MaterialId.iceJelly, MaterialId.toughHide], rare: MaterialId.iceCore, chance: rareChance),
        MonsterId.crystalGolem => (common: [MaterialId.lightJelly, MaterialId.roughGem], rare: MaterialId.gemLight, chance: rareChance),
        MonsterId.stormHawk => (common: [MaterialId.windJelly], rare: MaterialId.windCore, chance: rareChance),
        MonsterId.snowYeti => (common: [MaterialId.iceJelly, MaterialId.toughHide], rare: MaterialId.iceCore, chance: rareChance * 1.5),
        MonsterId.thunderbird => (common: [MaterialId.thunderJelly, MaterialId.windJelly], rare: MaterialId.thunderCore, chance: rareChance * 1.5),
        MonsterId.nightOwl => (common: [MaterialId.windJelly, MaterialId.butterflyDust], rare: MaterialId.windCore, chance: rareChance),
        MonsterId.shadowWolf => (common: [MaterialId.darkJelly, MaterialId.ratHide], rare: MaterialId.shadowCore, chance: rareChance),
        // 던전 2층 미궁 거미: 던전 보상은 그대로라 박쥐와 같은 표 (지도에는 나오지 않음)
        MonsterId.labSpider => (common: [MaterialId.batWing], rare: MaterialId.batFang, chance: rareChance),
        // 에르바르드 야생 수비대 (그 지방 재료)
        MonsterId.wildGriffin || MonsterId.wildKnightCaptain =>
          (common: [MaterialId.lightJelly], rare: MaterialId.stardust, chance: rareChance * 2),
        MonsterId.wildTroll || MonsterId.wildRuneGolem =>
          (common: [MaterialId.ironShard, MaterialId.metalJelly], rare: MaterialId.metalCore, chance: rareChance * 2),
        MonsterId.wildBoar || MonsterId.wildElfArcher =>
          (common: [MaterialId.twig, MaterialId.herb], rare: MaterialId.gemEarth, chance: rareChance * 2),
        MonsterId.wildLizardman || MonsterId.wildBanshee =>
          (common: [MaterialId.darkJelly], rare: MaterialId.gemDark, chance: rareChance * 2),
        MonsterId.wildLavaGolem || MonsterId.wildDragonCaptain =>
          (common: [MaterialId.fireJelly], rare: MaterialId.fireCore, chance: rareChance * 2),
        MonsterId.ashSlime || MonsterId.slime =>
          (common: [MaterialId.slimeJelly], rare: MaterialId.slimeCore, chance: rareChance),
        MonsterId.fireSlime =>
          (common: [MaterialId.fireJelly], rare: MaterialId.fireCore, chance: rareChance),
        MonsterId.waterSlime =>
          (common: [MaterialId.waterJelly], rare: MaterialId.waterCore, chance: rareChance),
        MonsterId.windSlime =>
          (common: [MaterialId.windJelly], rare: MaterialId.windCore, chance: rareChance),
        MonsterId.earthSlime =>
          (common: [MaterialId.mudJelly], rare: MaterialId.earthCore, chance: rareChance),
        MonsterId.lightSlime =>
          (common: [MaterialId.lightJelly], rare: MaterialId.lightCore, chance: 0.15),
        MonsterId.darkSlime =>
          (common: [MaterialId.darkJelly], rare: MaterialId.shadowCore, chance: 0.15),
        MonsterId.iceSlime =>
          (common: [MaterialId.iceJelly], rare: MaterialId.iceCore, chance: rareChance),
        MonsterId.thunderSlime =>
          (common: [MaterialId.thunderJelly], rare: MaterialId.thunderCore, chance: rareChance),
        MonsterId.metalSlime =>
          (common: [MaterialId.metalJelly], rare: MaterialId.metalCore, chance: rareChance),
        MonsterId.poisonSlime =>
          (common: [MaterialId.poisonJelly], rare: MaterialId.poisonCore, chance: rareChance),
        MonsterId.giantRat =>
          (common: [MaterialId.ratHide], rare: MaterialId.glossyFur, chance: rareChance),
        MonsterId.hornRabbit => (
            common: [MaterialId.rabbitMeat, MaterialId.smallHorn],
            rare: MaterialId.goldenRabbitFur,
            chance: rareChance
          ),
        MonsterId.babyBoar => (
            common: [MaterialId.boarMeat, MaterialId.toughHide],
            rare: MaterialId.smallTusk,
            chance: rareChance
          ),
        MonsterId.labyrinthBat =>
          (common: [MaterialId.batWing], rare: MaterialId.batFang, chance: rareChance),
        MonsterId.shadowButterfly => (
            common: [MaterialId.butterflyDust],
            rare: MaterialId.sleepPowder,
            chance: rareChance
          ),
        MonsterId.labyrinthWarden => (
            common: [MaterialId.wardenShard],
            rare: MaterialId.labyrinthCore,
            chance: rareChance
          ),
        // 새 보스: 전용 재료는 던전 보상에서 따로 준다
        MonsterId.fireSlimeKing ||
        MonsterId.frostWolfKing ||
        MonsterId.ancientTreant ||
        MonsterId.shadowBatQueen ||
        MonsterId.thunderGriffin =>
          (common: [MaterialId.wardenShard], rare: MaterialId.labyrinthCore, chance: rareChance),
        // 예전 정령 몬스터 (지금은 나오지 않음) · 분신·본체 (재료 대신 유품)
        MonsterId.ashRage ||
        MonsterId.ashSorrow ||
        MonsterId.ashGreed ||
        MonsterId.ashFear ||
        MonsterId.ashLonely ||
        MonsterId.ashKing ||
        MonsterId.dummy ||
        MonsterId.dummyHard ||
        MonsterId.dummyElement ||
        MonsterId.trainingGolem ||
        // 하이랜드: 하늘 재료는 섬 보상에서 따로 준다
        MonsterId.guardWind ||
        MonsterId.guardThunder ||
        MonsterId.guardLight ||
        MonsterId.guardIce ||
        MonsterId.guardWater ||
        MonsterId.stoneSoldier ||
        // 구름 미로 몬스터: 하늘 돌 조각 · 섬 젤리는 섬 보상에서 따로
        MonsterId.cloudSheep ||
        MonsterId.galeHawk ||
        MonsterId.thunderRam ||
        MonsterId.sparkWisp ||
        MonsterId.goldScarab ||
        MonsterId.sunPixie ||
        MonsterId.icicleFox ||
        MonsterId.snowSprite ||
        MonsterId.rainbowKoi ||
        MonsterId.mistJelly ||
        // 3막: 저쪽 몬스터는 장비·금화를 따로 준다
        MonsterId.ashHounds ||
        MonsterId.ashArmor ||
        MonsterId.ashWolfAlpha ||
        // 파티 보스는 보스 재료를 따로 준다
        MonsterId.partyGolem ||
        MonsterId.partyHydra ||
        MonsterId.partyWyvern ||
        MonsterId.partyKraken ||
        // 지역 2~5 보스
        MonsterId.orcCaptain ||
        MonsterId.ashCart ||
        MonsterId.metalColossus ||
        MonsterId.spiderQueen ||
        MonsterId.ashElder ||
        MonsterId.ashTortoise ||
        MonsterId.cultPriests ||
        MonsterId.ashCaptain ||
        MonsterId.ashBeasts ||
        MonsterId.youngRedDragon ||
        MonsterId.orben ||
        MonsterId.orbenAsh ||
        MonsterId.phoenixMother ||
        MonsterId.raidGiant ||
        MonsterId.raidDragon ||
        MonsterId.raidLich ||
        MonsterId.raidTortoise ||
        MonsterId.garrisonClone ||
        MonsterId.blackGuard ||
        MonsterId.blackCaptain ||
        MonsterId.cloneWarrior ||
        MonsterId.cloneKnight ||
        MonsterId.cloneArcher ||
        MonsterId.cloneMage ||
        MonsterId.clonePriest ||
        MonsterId.cloneRogue ||
        MonsterId.roughWaterSpirit || MonsterId.lostStoneSpirit =>
          (common: [MaterialId.slimeJelly], rare: MaterialId.slimeCore, chance: rareChance),
      };

  /// 묶음 115 전리품 재료: 새 종 일곱이 하나씩 (귀한 재료와 따로 한 번 더 · 같은 확률)
  static MaterialId? trophyOf(MonsterId m) => switch (m) {
        MonsterId.marshToad => MaterialId.toadHide,
        MonsterId.wanderLantern => MaterialId.lanternWick,
        MonsterId.nightOwl => MaterialId.owlFeather,
        MonsterId.bigClawCrab => MaterialId.crabShell,
        MonsterId.crystalGolem => MaterialId.crystalShard,
        MonsterId.stormHawk => MaterialId.stormFeather,
        MonsterId.snowYeti => MaterialId.yetiFur,
        _ => null,
      };

  /// 전리품 재료 → 그 몬스터
  static MonsterId? trophyMonster(MaterialId m) {
    for (final id in MonsterId.values) {
      if (trophyOf(id) == m) return id;
    }
    return null;
  }

  /// 초반에 아직 쓸 곳이 없는 재료 → 초반 제작에 쓰는 재료
  static const earlyCommon = {
    MaterialId.fireJelly: MaterialId.slimeJelly,
    MaterialId.waterJelly: MaterialId.slimeJelly,
    MaterialId.windJelly: MaterialId.slimeJelly,
    MaterialId.mudJelly: MaterialId.slimeJelly,
    MaterialId.lightJelly: MaterialId.slimeJelly,
    MaterialId.darkJelly: MaterialId.slimeJelly,
    MaterialId.iceJelly: MaterialId.slimeJelly,
    MaterialId.thunderJelly: MaterialId.slimeJelly,
    MaterialId.metalJelly: MaterialId.slimeJelly,
    MaterialId.poisonJelly: MaterialId.slimeJelly,
    MaterialId.rabbitMeat: MaterialId.smallHorn,
    MaterialId.boarMeat: MaterialId.toughHide,
  };

  // ───────────── 단계 몬스터도 물약 재료 (숨김)

  /// 단계 몬스터(2~5단계 · 밤 몬스터)가 물약 재료(슬라임 젤리 · 물 젤리 · 나비 가루)를 줄 확률
  static const double potionMatChance = 0.4;

  /// 단계 몬스터가 그 장소 속성 젤리(진흙 · 빛 · 번개 등, 1단계 속성 슬라임만 주던 것)를 줄 확률
  static const double elementJellyChance = 0.2;

  static bool nightTier(MonsterId m) {
    for (var t = 2; t <= 5; t++) {
      if (FieldMonsterRules.tierNight(t).contains(m)) return true;
    }
    return false;
  }

  /// 숲 · 공원 · 도시 · 그 밖 → 슬라임 젤리 · 물가 · 바다 → 물 젤리 · 산 → 반반 · 밤 몬스터 → 나비 가루
  static MaterialId potionMatFor(MonsterId m, LandKind? land, math.Random rng) {
    if (nightTier(m)) return MaterialId.butterflyDust;
    return switch (land) {
      LandKind.water || LandKind.sea => MaterialId.waterJelly,
      LandKind.mountain => rng.nextBool() ? MaterialId.slimeJelly : MaterialId.waterJelly,
      _ => MaterialId.slimeJelly,
    };
  }

  static const Map<Element, MaterialId> elementJelly = {
    Element.fire: MaterialId.fireJelly,
    Element.water: MaterialId.waterJelly,
    Element.wind: MaterialId.windJelly,
    Element.earth: MaterialId.mudJelly,
    Element.light: MaterialId.lightJelly,
    Element.dark: MaterialId.darkJelly,
    Element.ice: MaterialId.iceJelly,
    Element.thunder: MaterialId.thunderJelly,
    Element.metal: MaterialId.metalJelly,
    Element.poison: MaterialId.poisonJelly,
  };

  /// 그 장소 속성 젤리 (밤은 어둠 · 장소 속성이 없으면 빛 · 진흙 중 하나)
  static MaterialId elementJellyFor(MonsterId m, LandKind? land, math.Random rng) {
    if (nightTier(m)) return MaterialId.darkJelly;
    final els = FieldMonsterRules.landElements(land).toList();
    if (els.isEmpty) return rng.nextBool() ? MaterialId.lightJelly : MaterialId.mudJelly;
    return elementJelly[els[rng.nextInt(els.length)]]!;
  }

  /// 도감 「떨어뜨리는 것」: 단계 몬스터의 물약 재료 (장소마다 다름)
  static List<MaterialId> codexPotionMats(MonsterId m) {
    if (!FieldMonsterRules.isTierMonster(m)) return const [];
    return nightTier(m)
        ? const [MaterialId.butterflyDust]
        : const [MaterialId.slimeJelly, MaterialId.waterJelly];
  }

  // ───────────── 1단계에만 기대던 레시피 재료도 단계 몬스터가 가끔 (물약 재료보다 드물게) (#424)
  static const double tierRecipeChance = 0.15;

  /// 토끼 고기 · 작은 엄니: 숲 · 공원 · 산 / 잠의 가루: 밤 / 황금빛 토끼털: 희귀 · 전설 수식어 (장소 상관없음)
  static List<MaterialId> tierRecipeMats(MonsterId m, LandKind? land, {bool rareMod = false}) => [
        if (nightTier(m)) MaterialId.sleepPowder,
        if (!nightTier(m) && (land == LandKind.forest || land == LandKind.park || land == LandKind.mountain)) ...[
          MaterialId.rabbitMeat,
          MaterialId.smallTusk,
        ],
        if (rareMod) MaterialId.goldenRabbitFur,
      ];

  /// 도감 「떨어뜨리는 것」 (가끔): 장소 · 수식어 따라 나오는 것 모두
  static List<MaterialId> codexTierRecipeMats(MonsterId m) {
    if (!FieldMonsterRules.isTierMonster(m)) return const [];
    return nightTier(m)
        ? const [MaterialId.sleepPowder, MaterialId.goldenRabbitFur]
        : const [MaterialId.rabbitMeat, MaterialId.smallTusk, MaterialId.goldenRabbitFur];
  }

  /// 필드 몬스터 한 마리: 그 몬스터 재료 1 (+귀한 재료). [rareBonus] 는 행운 보너스.
  /// 단계 몬스터는 물약 재료 · 장소 속성 젤리도 가끔 ([land] 는 잡은 자리 장소)
  // ───────────── #561 지도 몬스터 단계(FieldMonsterRules.tierOf)마다 재료가 좋아짐 (숨은 값)

  /// 단계마다 귀한 재료 확률에 더하는 몫 (1단계 10% 기준 → 12 · 14 · 17 · 20%)
  static const List<double> tierRareAdd = [0, 0.02, 0.04, 0.07, 0.10];

  /// 「가끔」 광석 · 「아주 가끔」 빛나는 코어
  static const double tierOreChance = 0.15;
  static const double tierGlowChance = 0.03;

  /// 희귀 · 전설 수식어: 그 단계 값에 더함
  static const double modRareAdd = 0.05, modOreAdd = 0.10;

  /// 단계마다 기본 재료 수 (1 · 1~2 · 1~2 · 2 · 2~3)
  static int tierCommon(int tier, math.Random rng) => switch (tier) {
        <= 1 => 1,
        2 || 3 => 1 + (rng.nextBool() ? 1 : 0),
        4 => 2,
        _ => 2 + (rng.nextBool() ? 1 : 0),
      };

  /// 단계마다 가끔 나오는 광석 (4단계는 은 광석도 · 5단계는 흑철도)
  static MaterialId? tierOre(int tier, math.Random rng) => switch (tier) {
        2 => MaterialId.ironShard,
        3 => MaterialId.silverOre,
        4 => rng.nextDouble() < 0.3 ? MaterialId.silverOre : MaterialId.darkIronOre,
        >= 5 => rng.nextDouble() < 0.3 ? MaterialId.darkIronOre : MaterialId.mithrilOre,
        _ => null,
      };

  static const List<MaterialId> glowCores = [
    MaterialId.glowFireCore, MaterialId.glowWaterCore, MaterialId.glowWindCore, MaterialId.glowEarthCore,
    MaterialId.glowLightCore, MaterialId.glowShadowCore, MaterialId.glowIceCore, MaterialId.glowThunderCore,
    MaterialId.glowMetalCore, MaterialId.glowPoisonCore,
  ];

  /// 그 몬스터의 귀한 코어에 맞는 빛나는 코어 (코어가 아니면 아무거나)
  static MaterialId glowFor(MonsterId m, math.Random rng) => switch (dropsOf(m).rare) {
        MaterialId.fireCore => MaterialId.glowFireCore,
        MaterialId.waterCore => MaterialId.glowWaterCore,
        MaterialId.windCore => MaterialId.glowWindCore,
        MaterialId.earthCore => MaterialId.glowEarthCore,
        MaterialId.lightCore => MaterialId.glowLightCore,
        MaterialId.shadowCore => MaterialId.glowShadowCore,
        MaterialId.iceCore => MaterialId.glowIceCore,
        MaterialId.thunderCore => MaterialId.glowThunderCore,
        MaterialId.metalCore => MaterialId.glowMetalCore,
        MaterialId.poisonCore => MaterialId.glowPoisonCore,
        _ => glowCores[rng.nextInt(glowCores.length)],
      };

  /// #572 의뢰 보상에 더하는 그 레벨 단계 재료 1~2개 (광석 하나 + 반쯤 귀한 재료 하나)
  static Map<MaterialId, int> questTier(int level, math.Random rng) {
    final tier = FieldMonsterRules.tierOf(level);
    final out = <MaterialId, int>{tierOre(tier, rng) ?? MaterialId.ironShard: 1};
    if (rng.nextBool()) {
      final rs = Materials.rares;
      final r = rs[rng.nextInt(rs.length)];
      out[r] = (out[r] ?? 0) + 1;
    }
    return out;
  }

  /// 도감 「떨어뜨리는 것」: 지금 단계에서 가끔 나오는 광석 · 빛나는 코어 (지도에 나오는 몬스터만)
  static List<MaterialId> codexTierMats(MonsterId m, int tier) {
    if (tier <= 1 || !onMap(m)) return const [];
    return switch (tier) {
      2 => const [MaterialId.ironShard],
      3 => const [MaterialId.silverOre],
      4 => const [MaterialId.darkIronOre, MaterialId.silverOre],
      _ => [MaterialId.mithrilOre, MaterialId.darkIronOre, glowFor(m, math.Random(0))],
    };
  }

  /// 지도(현실)에서 잡을 수 있는 몬스터인지
  static bool onMap(MonsterId m) =>
      FieldMonsterRules.isTierMonster(m) ||
      FieldMonsterRules.commonWeights.any((w) => w.$1 == m) ||
      FieldMonsterRules.slimeWeights.any((w) => w.$1 == m);

  /// 지도 몬스터 한 마리 재료. [tier] = 지도 몬스터 단계 (1~5, 원정 · 직접 사냥 · 펫 원정 같은 표)
  static Map<MaterialId, int> field(MonsterId m, math.Random rng,
      {double rareBonus = 0, bool early = false, LandKind? land, bool rareMod = false, int tier = 1}) {
    final d = dropsOf(m);
    final t = early ? 1 : tier.clamp(1, 5);
    final out = <MaterialId, int>{};
    for (var i = tierCommon(t, rng); i > 0; i--) {
      var common = d.common[rng.nextInt(d.common.length)];
      // 처음(Lv.5까지)엔 바로 쓰는 재료만. 속성 젤리 → 슬라임 젤리
      if (early) common = earlyCommon[common] ?? common;
      out[common] = (out[common] ?? 0) + 1;
    }
    final rareChance = d.chance + rareBonus + tierRareAdd[t - 1] + (rareMod && t > 1 ? modRareAdd : 0);
    if (rng.nextDouble() < rareChance) out[d.rare] = (out[d.rare] ?? 0) + 1;
    // 묶음 115 전리품 재료: 귀한 재료와 따로 한 번 더 (같은 확률)
    if (trophyOf(m) case final trophy? when rng.nextDouble() < rareChance) {
      out[trophy] = (out[trophy] ?? 0) + 1;
    }
    if (tierOre(t, rng) case final ore? when rng.nextDouble() < tierOreChance + (rareMod ? modOreAdd : 0)) {
      out[ore] = (out[ore] ?? 0) + 1;
    }
    if (t >= 5 && rng.nextDouble() < tierGlowChance + (rareMod ? tierGlowChance : 0)) {
      final g = glowFor(m, rng);
      out[g] = (out[g] ?? 0) + 1;
    }
    if (FieldMonsterRules.isTierMonster(m)) {
      if (rng.nextDouble() < potionMatChance) {
        final p = potionMatFor(m, land, rng);
        out[p] = (out[p] ?? 0) + 1;
      }
      if (rng.nextDouble() < elementJellyChance) {
        final j = elementJellyFor(m, land, rng);
        out[j] = (out[j] ?? 0) + 1;
      }
      final rm = tierRecipeMats(m, land, rareMod: rareMod);
      if (rm.isNotEmpty && rng.nextDouble() < tierRecipeChance) {
        final r = rm[rng.nextInt(rm.length)];
        out[r] = (out[r] ?? 0) + 1;
      }
    }
    return out;
  }

  /// 던전 한 번: 클리어 박쥐 날개 2 + 문지기의 돌조각 1 (+미궁 핵 10%, 박쥐 송곳니 10%),
  /// 실패 박쥐 날개 1
  static Map<MaterialId, int> dungeon(
      {required bool cleared,
      required math.Random rng,
      MonsterId boss = MonsterId.labyrinthWarden}) {
    if (!cleared) return {MaterialId.batWing: 1};
    return {
      MaterialId.batWing: 2,
      MaterialId.wardenShard: 1,
      if (rng.nextDouble() < rareChance) MaterialId.labyrinthCore: 1,
      if (rng.nextDouble() < rareChance) MaterialId.batFang: 1,
      // 보스 전용 재료 1개(확정) + 보스 장비 조각 30%
      bossMaterial(boss): 1,
      if (rng.nextDouble() < bossShardChance) MaterialId.bossShard: 1,
    };
  }

  static const double bossShardChance = 0.30;

  /// 보스마다 전용 재료
  static MaterialId bossMaterial(MonsterId boss) => switch (boss) {
        MonsterId.fireSlimeKing => MaterialId.bossKingOrb,
        MonsterId.frostWolfKing => MaterialId.bossFrostFang,
        MonsterId.ancientTreant => MaterialId.bossTreantHeart,
        MonsterId.shadowBatQueen => MaterialId.bossQueenWing,
        MonsterId.thunderGriffin => MaterialId.bossThunderFeather,
        _ => MaterialId.bossWardenHeart,
      };
}
