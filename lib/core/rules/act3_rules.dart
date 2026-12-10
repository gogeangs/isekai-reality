import 'dart:math' as math;

import 'element_rules.dart';
import 'equipment_rules.dart';
import 'job_rules.dart' show josaOf;
import 'monsters.dart';
import 'rule_constants.dart';
import 'battle_rules.dart';

/// 3막 다리 너머 탐험: 틀 — 열리는 때 · 걸음(다음 지역 길 · 여정 기력) · 지역
/// 동료(이야기 동료 · 이름 없는 동료 · 모집권) · 지역 1 필드 사냥과 전리품.
/// 숫자는 개발이 정한 숨은 값(처음 값, 테스트로 조정). 화면엔 문장만 — 동료 능력치만 숫자로 보여 줌.

// ───────────── 지역 · 장소

enum Region { baldrin, selenia, elowin, morval, aurel }

enum SpotKind { town, field, dungeon, hidden }

class PlaceInfo {
  const PlaceInfo(this.id, this.name, this.kind, this.x, this.y, {this.monster, this.background});

  final String id;
  final String name;
  final SpotKind kind;

  /// 지역 지도 그림 위 자리 (가로 · 세로 비율)
  final double x, y;

  /// 필드에서 만나는 몬스터
  final MonsterId? monster;

  /// 싸울 때 배경 (그림이 오기 전엔 임시)
  final String? background;
}

class RegionInfo {
  const RegionInfo({
    required this.id,
    required this.name,
    required this.level,
    required this.element,
    required this.blurb,
    this.places = const [],
  });

  final Region id;
  final String name;

  /// 들어갈 수 있는 레벨
  final int level;
  final Element element;

  /// 세계 지도 한 줄
  final String blurb;
  final List<PlaceInfo> places;

  String get map => 'assets/images/map_region_${id.name}.webp';
}

// ───────────── 동료

enum AllyRace { elf, dwarf, fairy, dragonkin, catfolk, foxfolk, merfolk, starchild }

enum AllyJob { warrior, archer, mage, priest, rogue, knight }

/// 이야기 동료 (이번 묶음: 리안 · 가렌. 나머지는 그 지역 묶음에서)
/// 니아 · 바르칸(셀레니아) · 포포(엘로윈) · 세라(모르발) · 테오(아우렐)
enum StoryAlly { lian, garen, nia, barkan, popo, sera, teo }

/// 동료 스킬이 하는 일 (숨은 규칙, 화면엔 문장만)
enum AllySkillKind {
  hit, // 큰 피해
  hits, // 여러 번
  crit, // 꼭 치명타
  stun, // 피해 + 적 한 턴 멈춤
  partyAtk, // 몇 턴 아군 공격 세짐
  partyDef, // 몇 턴 아군 받는 피해 줄어듦
  partyNext, // 아군 모두 다음 공격 세짐
  lamp, // 몇 턴 빗나가지 않음 + 잿빛·어둠에 피해 더
  partyCount, // 함께한 수만큼 연달아
  rally, // 공격·방어 크게 + 강타 바로 참
  selfAtk, // 몇 턴 자기 공격 세짐
  lowHp, // 체력이 낮을수록 아주 큰 피해
  fullHp, // 적이 다치지 않았으면 아주 큰 피해
  element, // 속성 피해
  weak, // 약점이면 큰 피해
  barrier, // 다음 공격 한 번 막음
  healOne, // 아군 하나 회복
  healAll, // 아군 모두 회복
  regen, // 몇 턴 아군 모두 조금씩 회복
  cleanse, // 나쁜 효과 지움
  miracle, // 아군 모두 크게 회복 + 쓰러진 동료 일으킴
  steal, // 피해 조금 + 이기면 전리품 하나 더
  poison, // 몇 턴 독
  breakDef, // 피해 + 적 방어 약해짐
  taunt, // 몇 턴 대신 맞음
  guardSelf, // 몇 턴 자기 받는 피해 크게 줄어듦
  oath, // 아군 모두 보호막 + 몇 턴 반격
}

class AllySkillInfo {
  const AllySkillInfo(this.name, this.text, this.kind, {this.power = 1, this.hits = 1, this.turns = 3});

  final String name;

  /// 화면 문장 (숫자 없이)
  final String text;
  final AllySkillKind kind;

  /// 피해·회복 배율 (숨김)
  final double power;
  final int hits;
  final int turns;
}

class AllyTraitInfo {
  const AllyTraitInfo(this.id, this.name,
      {this.attack = 0, this.hp = 0, this.crit = 0, this.charge = 0, this.heal = 0, this.ash = 0, this.element});

  final String id;
  final String name;

  /// 숨은 효과 (배율 더하기)
  final double attack, hp, crit, heal, ash;

  /// 스킬이 이만큼 빨리 참 (틱)
  final int charge;

  /// 그 속성 피해 더 (「불을 잘 다룸」)
  final Element? element;
}

class Act3Rules {
  Act3Rules._();

  // ───────────── 열리는 때

  /// Lv.21 + 본체를 쓰러뜨린 뒤 (결말 뒤 만남을 지난 계정)
  static const int openLevel = 21;

  /// 처음 다리를 건널 때 장면 (첫 펫 · 리안 · 가렌). (말하는 이: 'lian' · 'garen' · 'pet', 대사)
  static const String bridgeImage = 'assets/images/ending_04_bridge.webp';
  static const List<(String, String)> bridgeScene = [
    ('lian', '준비됐어요? 저는 저쪽에서 건너온 사람이라, 이쪽에서 건너가는 건 처음이에요.'),
    ('garen', '테오 녀석이 저 너머 어딘가에 있다! 지팡이를 짚어도 앞장은 내가 선다!'),
    ('pet', '다리 끝에 커다란 등불이 꺼져 있어… 저게 저쪽 세계의 등불일까?'),
    ('lian', '가요. 이번엔 셋이서요.'),
  ];

  // ───────────── 걸음: 다음 지역 길 · 여정 기력

  // ───────────── 다음 지역 길 = 「길의 단서」 3개 (또는 걸어서 2만 보)

  /// 단서 수 · 못 찾아도 넘어가는 걸음
  static const int clueCount = 3;
  static const int roadSteps = 20000;

  /// 단서 ① 이야기 (중간 보스) · ② 탐색 (필드 「낡은 이정표」) · ③ 마차 탐색
  static const int clueStory = 1, clueSearch = 2, clueCart = 3;

  /// ② 필드에서 이기면 (같은 날 같은 장소 한 번만 굴림)
  static const double clueSearchChance = 0.15;

  /// ③ 마차 탐색에서 (아직 없을 때)
  static const double clueCartChance = 0.7;

  /// 「또는 걸어서」 막대를 채우는 몫 (걷기 · 싸움 · 마차)
  static const String srcWalk = 'walk', srcFight = 'fight', srcCart = 'cart';
  static const List<String> roadSources = [srcWalk, srcFight, srcCart];
  static String roadSourceName(String k) => switch (k) {
        srcWalk => '걷기',
        srcFight => '싸움',
        _ => '마차',
      };

  /// 3막 싸움을 이기면 (필드 · 성벽길 · 둥지 · 사건 / 요새 층 / 중간 / 숨은 / 등불 보스)
  static const int roadFieldWin = 400;
  static const int roadFloorWin = 800;
  static const int roadMidWin = 1200;
  static const int roadDenWin = 1500;
  static const int roadLampWin = 2000;

  // ───────────── 마차 임무 (탐색 · 호위)

  /// 하루 2번 · 금화 (지역마다 오름) · 돌아오는 시간
  static const int cartPerDay = 2;
  static int cartGold(int region) => 300 + 100 * region;
  static const Duration cartExplore = Duration(minutes: 30);
  static const Duration cartEscort = Duration(minutes: 60);

  /// 돌아오면 「또는 걸어서」 막대에
  static const int roadCart = 1500;

  /// 탐색: 그 지역 재료 · 가끔 숨은 장소
  static const int cartExploreMats = 3;
  static const double cartHiddenChance = 0.15;

  /// 호위: 금화 · 장비 · 가끔 돌아와서 싸움 (이기면 금화 더)
  static int cartEscortGold(int region, int allies) => (500 + 200 * region) * (allies >= 2 ? 13 : 10) ~/ 10;
  static const double cartEscortGear = 0.5;
  static const double cartAmbushChance = 0.25;
  static int cartAmbushGold(int region) => 300 + 150 * region;

  /// #578 마차 임무에서 돌아온 동료 경험치: 한 레벨 몫의 탐색 10% · 호위 20% · 습격 이기면 +10%
  /// (× 뒤처짐 배수, 주인공 레벨 넘지 않음)
  static const double cartExploreExp = 0.10;
  static const double cartEscortExp = 0.20;
  static const double cartAmbushExp = 0.10;



  /// 96 3막 싸움 한 번에 내 장비가 닳는 만큼
  /// (필드 · 성벽길 · 둥지 · 사건 = 내 필드 사냥 1, 요새 층 · 보스 = 내 던전 2). 지면 내 장비 +2는 따로(_defeated)
  static int fightWear(bool dungeon) => dungeon ? EquipmentRules.dungeonWear : EquipmentRules.fieldWear;

  /// 동료 장비는 내 장비의 절반만 닳음 (#484)
  static const double allyWearRate = 0.5;

  /// 동료 장비 하나가 [n](내 장비가 닳는 값)만큼 싸운 뒤: (새 내구도, 남은 몫)
  static (int, double) allyWearStep(int durability, double carry, int n) {
    final total = carry + n * allyWearRate;
    final whole = total.floor();
    final d = durability - whole < 0 ? 0 : durability - whole;
    return (d, d == 0 ? 0.0 : total - whole);
  }

  /// 동료 장비가 망가졌을 때 위 알림
  static String allyBrokenLine(String ally, String item) => '${ally}의 ${josaOf(item, '이/가')} 망가졌어요 · 대장간에서 고쳐요';

  /// 여정 기력 (원정 기력과 따로)
  static const int energyMax = 100;
  static const int energyPerStep = 10; // 1,000보마다
  static const int energyStepUnit = 1000;
  static const int energyField = 10; // 필드 사냥 1번 (5 → 10) (#447)
  static const int energyFloor = 20; // 던전 한 층 · 숨은 보스 (10 → 20) (#447)

  /// 모집권: 5,000보마다 1장 (하루 2장까지) · 광고 하루 1장 · 던전 끝 1 · 서브 1 · 등불 5
  static const int ticketSteps = 5000;
  static const int ticketStepsPerDay = 2;
  static const int ticketLamp = 5;

  /// 처음 3막이 열릴 때 리안이 건네는 모집권 (첫 모험가를 바로 만나 보게)
  static const int ticketStarter = 1;

  // ───────────── 지역 5곳 (지역 1만 이번 묶음에서 장소가 있음)

  static const List<RegionInfo> regions = [
    RegionInfo(
      id: Region.baldrin,
      name: '발드린 관문',
      level: 21,
      element: Element.light,
      blurb: '다리 끝 무너진 문지기 초소',
      places: [
        PlaceInfo('baldrin_town', '피난민 야영지', SpotKind.town, 0.48, 0.60),
        PlaceInfo('baldrin_ashplain', '잿빛 들판', SpotKind.field, 0.17, 0.50,
            monster: MonsterId.goblinRaider, background: 'assets/images/bg_field_mountain.webp'),
        PlaceInfo('baldrin_wallroad', '무너진 성벽길', SpotKind.field, 0.80, 0.48,
            monster: MonsterId.skeletonGuard, background: 'assets/images/bg_gate.webp'),
        PlaceInfo('baldrin_wolfhill', '은빛 늑대의 언덕', SpotKind.field, 0.14, 0.16,
            monster: MonsterId.harpy, background: 'assets/images/bg_field_forest.webp'),
        PlaceInfo('baldrin_fort', '문지기 지하 요새', SpotKind.dungeon, 0.56, 0.17),
        PlaceInfo('baldrin_windden', '???', SpotKind.hidden, 0.89, 0.16),
      ],
    ),
    RegionInfo(id: Region.selenia, name: '셀레니아 대장터', level: 23, element: Element.metal, blurb: '불 꺼진 큰 장터', places: [
      PlaceInfo('selenia_town', '불 꺼진 대장터', SpotKind.town, 0.45, 0.45),
      PlaceInfo('selenia_caravan', '대상의 길', SpotKind.field, 0.18, 0.70,
          monster: MonsterId.orcMerc, background: 'assets/images/bg_selenia_caravan.webp'),
      PlaceInfo('selenia_mine', '버려진 광산', SpotKind.field, 0.82, 0.12,
          monster: MonsterId.koboldMiner, background: 'assets/images/bg_selenia_mine.webp'),
      PlaceInfo('selenia_stardust', '별가루 골짜기', SpotKind.field, 0.15, 0.38,
          monster: MonsterId.gargoyle, background: 'assets/images/bg_selenia_stardust.webp'),
      PlaceInfo('selenia_vault', '흑등 상회 지하 금고', SpotKind.dungeon, 0.50, 0.18),
      PlaceInfo('selenia_vein', '???', SpotKind.hidden, 0.88, 0.50, background: 'assets/images/bg_selenia_vein.webp'),
    ]),
    RegionInfo(id: Region.elowin, name: '엘로윈 숲', level: 25, element: Element.earth, blurb: '잠든 고목의 숲', places: [
      PlaceInfo('elowin_town', '잎사귀 마을', SpotKind.town, 0.52, 0.45),
      PlaceInfo('elowin_vinepath', '잿빛 덩굴 숲길', SpotKind.field, 0.30, 0.78,
          monster: MonsterId.treant, background: 'assets/images/bg_elowin_vinepath.webp'),
      PlaceInfo('elowin_spring', '멈춘 샘물 연못', SpotKind.field, 0.75, 0.68,
          monster: MonsterId.dryad, background: 'assets/images/bg_elowin_spring.webp'),
      PlaceInfo('elowin_mushroom', '버섯 안개 언덕', SpotKind.field, 0.15, 0.15,
          monster: MonsterId.giantSpider, background: 'assets/images/bg_elowin_mushroom.webp'),
      PlaceInfo('elowin_roots', '고목의 뿌리 미궁', SpotKind.dungeon, 0.52, 0.12),
      PlaceInfo('elowin_mosspond', '???', SpotKind.hidden, 0.12, 0.60,
          background: 'assets/images/bg_elowin_mosspond.webp'),
    ]),
    RegionInfo(id: Region.morval, name: '모르발 왕도', level: 27, element: Element.dark, blurb: '다시 일어서는 왕도', places: [
      PlaceInfo('morval_town', '왕도 아랫마을', SpotKind.town, 0.55, 0.55),
      PlaceInfo('morval_ruins', '무너진 성벽 밖 폐허', SpotKind.field, 0.18, 0.80,
          monster: MonsterId.vampireBat, background: 'assets/images/bg_morval_ruins.webp'),
      PlaceInfo('morval_crypt', '왕실 지하 묘지', SpotKind.field, 0.85, 0.42,
          monster: MonsterId.wraith, background: 'assets/images/bg_morval_crypt.webp'),
      PlaceInfo('morval_lake', '잿빛 안개 호수', SpotKind.field, 0.12, 0.32,
          monster: MonsterId.ghoul, background: 'assets/images/bg_morval_lake.webp'),
      PlaceInfo('morval_tower', '잿빛 왕좌의 탑', SpotKind.dungeon, 0.62, 0.08),
      PlaceInfo('morval_stable', '???', SpotKind.hidden, 0.78, 0.22, background: 'assets/images/bg_morval_stable.webp'),
    ]),
    RegionInfo(id: Region.aurel, name: '아우렐 성소', level: 29, element: Element.fire, blurb: '모든 등불의 불이 시작된 곳', places: [
      PlaceInfo('aurel_town', '순례자 천막촌', SpotKind.town, 0.62, 0.72),
      PlaceInfo('aurel_pilgrim', '재가 내리는 순례길', SpotKind.field, 0.25, 0.62,
          monster: MonsterId.salamander, background: 'assets/images/bg_aurel_pilgrim.webp'),
      PlaceInfo('aurel_lava', '용암 협곡', SpotKind.field, 0.88, 0.48,
          monster: MonsterId.ifrit, background: 'assets/images/bg_aurel_lava.webp'),
      PlaceInfo('aurel_altar', '꺼져 가는 불꽃 제단', SpotKind.field, 0.15, 0.20,
          monster: MonsterId.koboldrake, background: 'assets/images/bg_aurel_altar.webp'),
      PlaceInfo('aurel_source', '여명의 근원', SpotKind.dungeon, 0.62, 0.10),
      PlaceInfo('aurel_nest', '???', SpotKind.hidden, 0.90, 0.15,
          background: 'assets/images/bg_aurel_phoenixnest.webp'),
    ]),
  ];

  static RegionInfo region(Region r) => regions[r.index];

  static PlaceInfo? place(String id) {
    for (final r in regions) {
      for (final p in r.places) {
        if (p.id == id) return p;
      }
    }
    return null;
  }

  /// 임시 배경 (그림이 오면 같은 이름으로 바꿔 끼움)
  static const String fallbackBackground = 'assets/images/bg_boss_warden.webp';

  // ───────────── 필드 몬스터 (지역 1, 정통 판타지)

  /// 그 레벨 필드 몬스터 대비 (동료 둘이 함께 싸우니 조금 세게)
  /// 요새 층 · 중간 보스 · 숨은 보스 세기 (지역 0~4마다, HP · 공격 모두 ×).
  /// (나) 새 기준 + 이야기 동료 둘이 그 지역 레벨에서 층 90% · 중간 보스 80% · 숨은 보스 40% 이기게.
  /// 필드는 그대로(거의 안 짐), 심층은 그대로(이 배수 없음).
  static const List<double> floorTune = [2.58, 2.6, 2.56, 2.43, 2.22];
  static const List<double> midTune = [2.58, 2.45, 2.26, 2.02, 1.73];
  static const List<double> hiddenTune = [2.06, 1.81, 1.54, 1.63, 1.39];

  /// 3막 적 레벨은 내 레벨을 따라오되 지역 레벨 + 5까지만 (#440)
  static const int foeLevelCap = 5;
  static int foeLevel(int level, int regionLevel) => math.min(math.max(level, regionLevel), regionLevel + foeLevelCap);

  static const double fieldHp = 1.8;
  static const double fieldAttack = 1.3;

  static Foe fieldFoe(MonsterId m, int level) {
    final b = BattleRules.fieldFoe(level: foeLevel(level, openLevel), monster: m);
    return Foe(
      monster: m,
      maxHp: math.max(1, (b.maxHp * fieldHp).round()),
      attack: math.max(1, (b.attack * fieldAttack).round()),
      defense: b.defense,
      speed: b.speed,
    );
  }

  /// 지역마다 몬스터 HP · 공격 · 경험치를 앞 지역보다 +5% (발드린 1 → 아우렐 × 1.22) (#516 · #521)
  /// 4막 레이드 보스 · 5막 영지도 차례마다 같은 배율
  static const double stepPower = 1.05; // 1.07 → 1.05 (#521)
  static double regionPower(int index) => math.pow(stepPower, index).toDouble();

  /// 3막 싸움 경험치 (필드 · 성벽길 · 둥지 · 사건 · 보스 · 갈림길 이야기) 기본값 배율 — 약 40% 낮춤 (#502)
  static const double expCut = 0.6;

  /// 필드 사냥 보상 (경험치 · 금화 · 장비): 경험치는 필드 몬스터 한 마리의 2배
  static const int fieldExp = RuleConstants.fieldMonsterExp * 2;
  static const int fieldGoldMin = 12;
  static const int fieldGoldMax = 28;

  /// 「발드린 문지기」 장비가 떨어질 확률
  static const double gearDrop = 0.25;

  /// 동료가 받는 경험치 (한 판)
  static const int allyExpField = 12;

  static int allyExpToNext(int level) => 40 + level * 4;

  /// 뒤처진 동료는 더 빨리 — 주인공보다 5 이상 낮으면 ×2 · 10 이상 ×3 · 15 이상 ×4 (숨은 값)
  static int allyCatchUp(int allyLevel, int heroLevel) {
    final gap = heroLevel - allyLevel;
    if (gap >= 15) return 4;
    if (gap >= 10) return 3;
    if (gap >= 5) return 2;
    return 1;
  }

  // ───────────── 동료 능력치 (숫자로 보여 줌)

  /// 이야기 동료 기준 능력치 (힘 · 체력 · 민첩 · 지능)
  static const int baseStat = 12;

  /// 이름 없는 동료 폭: 대부분 70~100%, 아주 가끔 100~110%
  static const double rollMin = 0.70;
  static const double rollHigh = 1.10;
  static const double highChance = 0.03;

  /// 특성 2개가 붙을 확률 (나머지는 1개) — ★5는 늘 2개
  static const double twoTraits = 0.30;

  /// #556 별 등급 뽑기: ★1~★5 확률(%) · 능력치 폭(힘 · 체력 · 민첩 · 지능 각각, 종족 +10%는 그 위에)
  static const List<double> starChances = [45, 30, 17, 7, 1];
  static const List<(int, int)> starRange = [(6, 10), (8, 12), (10, 14), (12, 16), (14, 18)];

  /// 별 하나 뽑기 (1~5)
  static int rollStar(math.Random r) {
    var u = r.nextDouble() * 100;
    for (var i = 0; i < starChances.length; i++) {
      if (u < starChances[i]) return i + 1;
      u -= starChances[i];
    }
    return 1;
  }

  /// 별을 모르는 예전 동료: 능력치 평균으로 (10 미만 ★1 · 11 미만 ★2 · 12 미만 ★3 · 그 이상 ★4)
  static int starOfStats(List<int> stats) {
    if (stats.isEmpty) return 1;
    final avg = stats.fold<int>(0, (s, v) => s + v) / stats.length;
    if (avg < 10) return 1;
    if (avg < 11) return 2;
    if (avg < 12) return 3;
    return 4;
  }

  /// 동료 공격·체력 (그 레벨 기준 각성자 대비, 능력치 12일 때)
  static const double allyAttack = 0.45;
  static const double allyHp = 0.70;

  /// 동료 스킬이 차는 틱
  static const int allyCharge = 7;

  /// 동료를 노리는 확률 (나머지는 각성자)
  static const double foeTargetsAlly = 0.35;

  /// 보유 한도 (이름 없는 동료): 처음 4 · 리안과 친해질 때마다 +1 (최대 +3)
  static const int rosterBase = 4;

  /// 내보낼 때 금화
  static const int releaseGold = 30;

  /// 스킬 포인트: 합류 뒤 동료 레벨 2마다 1 · ②·③ 1씩 · ④ 2
  static const int levelsPerPoint = 2;

  static int skillCost(int slot) => slot == 3
      ? 2
      : slot == 0
          ? 0
          : 1;

  // ───────────── 이야기 동료

  static ({
    String name,
    String image,
    String face,
    AllyJob role,
    String roleName,
    Element? element,
    List<int> stats,
    List<AllySkillInfo> skills
  }) story(StoryAlly a) => switch (a) {
        StoryAlly.lian => (
            name: '리안',
            image: 'assets/images/ally_lian.webp',
            face: 'assets/images/npc_lian.webp',
            role: AllyJob.warrior,
            roleName: '검 · 균형',
            element: null,
            stats: const [12, 12, 12, 12],
            skills: const [
              AllySkillInfo('각성자의 일격', '큰 피해를 줘요', AllySkillKind.hit, power: 3.0),
              AllySkillInfo('함께 걷는 발걸음', '아군 모두 다음 공격이 세져요', AllySkillKind.partyNext, power: 1.6),
              AllySkillInfo('등불 들기', '잠시 빗나가지 않고, 잿빛·어둠 몬스터에게 피해가 더 들어가요', AllySkillKind.lamp, power: 1.3),
              AllySkillInfo('혼자가 아닌 검', '함께한 동료 수만큼 연달아 베어요', AllySkillKind.partyCount, power: 1.4),
            ],
          ),
        StoryAlly.garen => (
            name: '가렌',
            image: 'assets/images/ally_garen.webp',
            face: 'assets/images/npc_garen.webp',
            role: AllyJob.knight,
            roleName: '지휘',
            element: null,
            stats: const [11, 14, 9, 12],
            skills: const [
              AllySkillInfo('교관의 호령', '잠시 아군 공격이 세져요', AllySkillKind.partyAtk, power: 1.3),
              AllySkillInfo('자세 교정', '잠시 아군이 받는 피해가 줄어요', AllySkillKind.partyDef, power: 0.7),
              AllySkillInfo('지팡이 후려치기', '피해를 주고 적을 한 턴 멈춰요', AllySkillKind.stun, power: 1.6),
              AllySkillInfo('신병 다섯의 함성', '아군 모두 공격·방어가 크게 오르고 강타가 바로 차요', AllySkillKind.rally, power: 1.5),
            ],
          ),
        // 지역 2~5 이야기 동료
        StoryAlly.nia => (
            name: '니아',
            image: 'assets/images/ally_nia.webp',
            face: 'assets/images/npc_nia.webp',
            role: AllyJob.rogue,
            roleName: '단검 · 연타',
            element: null,
            stats: const [11, 10, 15, 12],
            skills: const [
              AllySkillInfo('연속 찌르기', '빠르게 세 번 찔러요', AllySkillKind.hits, power: 0.95, hits: 3),
              AllySkillInfo('슬쩍하기', '이기면 전리품이 하나 더 나와요', AllySkillKind.steal, power: 1.0),
              AllySkillInfo('연막', '적의 다음 공격이 빗나가요', AllySkillKind.barrier),
              AllySkillInfo('그림자 급소', '꼭 급소를 찔러 아주 크게 다치게 해요', AllySkillKind.crit, power: 3.2),
            ],
          ),
        StoryAlly.barkan => (
            name: '바르칸',
            image: 'assets/images/ally_barkan.webp',
            face: 'assets/images/npc_barkan.webp',
            role: AllyJob.warrior,
            roleName: '도끼 · 불',
            element: Element.fire,
            stats: const [15, 14, 9, 10],
            skills: const [
              AllySkillInfo('상단의 도끼', '큰 피해를 줘요', AllySkillKind.hit, power: 2.9),
              AllySkillInfo('불 숨결', '불을 뿜어 크게 태워요', AllySkillKind.element, power: 2.4),
              AllySkillInfo('「허허, 흥정이지」', '잠시 적의 공격이 약해져요', AllySkillKind.partyDef, power: 0.75),
              AllySkillInfo('용인의 분노', '체력이 낮을수록 아주 큰 불 숨결을 뿜어요', AllySkillKind.lowHp, power: 3.2),
            ],
          ),
        StoryAlly.popo => (
            name: '포포',
            image: 'assets/images/ally_popo.webp',
            face: 'assets/images/npc_popo.webp',
            role: AllyJob.priest,
            roleName: '치유 · 대지',
            element: Element.earth,
            stats: const [9, 11, 12, 16],
            skills: const [
              AllySkillInfo('새싹 치유', '아군 하나를 회복해요', AllySkillKind.healOne, power: 0.32),
              AllySkillInfo('덩굴 묶기', '피해를 주고 적을 한 턴 멈춰요', AllySkillKind.stun, power: 1.2),
              AllySkillInfo('꽃가루 축복', '잠시 아군 모두 조금씩 회복해요', AllySkillKind.regen, power: 0.05),
              AllySkillInfo('숲의 깨어남', '아군 모두 크게 회복하고 나쁜 효과를 지워요', AllySkillKind.healAll, power: 0.42),
            ],
          ),
        StoryAlly.sera => (
            name: '세라',
            image: 'assets/images/ally_sera.webp',
            face: 'assets/images/npc_sera.webp',
            role: AllyJob.knight,
            roleName: '방패 · 막기',
            element: null,
            stats: const [12, 16, 10, 10],
            skills: const [
              AllySkillInfo('방패 밀치기', '피해를 주고 적을 잠시 약하게 해요', AllySkillKind.breakDef, power: 1.5),
              AllySkillInfo('맹세의 방패', '잠시 대신 맞아요', AllySkillKind.taunt),
              AllySkillInfo('근위의 반격', '잠시 받는 피해가 크게 줄고, 맞을 때마다 되받아쳐요', AllySkillKind.guardSelf, power: 0.45),
              AllySkillInfo('용서의 빛', '아군 모두 보호막을 두르고 잿빛 몬스터에게 큰 피해를 줘요', AllySkillKind.oath),
            ],
          ),
        StoryAlly.teo => (
            name: '테오',
            image: 'assets/images/ally_teo.webp',
            face: 'assets/images/npc_teo.webp',
            role: AllyJob.knight,
            roleName: '창 · 빛',
            element: Element.light,
            stats: const [14, 13, 12, 11],
            skills: const [
              AllySkillInfo('문지기의 찌르기', '피해를 주고 적의 방어를 약하게 해요', AllySkillKind.breakDef, power: 1.6),
              AllySkillInfo('빛의 창', '빛으로 찔러요. 약점이면 더 세요', AllySkillKind.weak, power: 2.8),
              AllySkillInfo('돌아온 자의 결의', '잠시 자기 공격이 크게 세져요', AllySkillKind.selfAtk, power: 1.4),
              AllySkillInfo('문을 지킨 창', '빛의 창을 크게 내리꽂아요', AllySkillKind.element, power: 3.6),
            ],
          ),
      };

  /// 가렌 스킬 ④는 동료 퀘스트 「신병 다섯의 명부」로 열림 (지역 1 묶음)
  /// 이야기 동료 ④는 그 동료 퀘스트를 끝내야 (리안은 처음부터)
  static bool lockedByQuest(StoryAlly a, int slot) => a != StoryAlly.lian && slot == 3;

  /// 직업에 잘 맞는 무기 (확정: 전사 검·도끼 / 궁수 활 / 마법사·사제 지팡이 / 도적 단검 / 기사 검·창).
  /// 활은 아직 활 장비가 없어 지역 5 「여명의 불꽃 활」 때 더함
  static const Map<AllyJob, Set<String>> jobWeapons = {
    AllyJob.warrior: {'sword', 'axe'},
    AllyJob.archer: {'bow'},
    AllyJob.mage: {'staff'},
    AllyJob.priest: {'staff'},
    AllyJob.rogue: {'dagger'},
    AllyJob.knight: {'sword', 'spear'},
  };

  /// 잘 맞는 무기를 들면 공격 + (숨김)
  static const double fitBonus = 0.10;

  // ───────────── 이름 없는 동료 (모험가 · 용병)

  static const Map<AllyRace, String> raceNames = {
    AllyRace.elf: '엘프',
    AllyRace.dwarf: '드워프',
    AllyRace.fairy: '요정',
    AllyRace.dragonkin: '용인',
    AllyRace.catfolk: '고양이 수인',
    AllyRace.foxfolk: '여우 수인',
    AllyRace.merfolk: '인어',
    AllyRace.starchild: '별의 아이',
  };

  static const Map<AllyJob, String> jobNames = {
    AllyJob.warrior: '전사',
    AllyJob.archer: '궁수',
    AllyJob.mage: '마법사',
    AllyJob.priest: '사제',
    AllyJob.rogue: '도적',
    AllyJob.knight: '기사',
  };

  /// 마법사 속성은 종족에 따라
  static const Map<AllyRace, Element> mageElement = {
    AllyRace.elf: Element.wind,
    AllyRace.dwarf: Element.earth,
    AllyRace.fairy: Element.light,
    AllyRace.dragonkin: Element.fire,
    AllyRace.catfolk: Element.dark,
    AllyRace.foxfolk: Element.thunder,
    AllyRace.merfolk: Element.water,
    AllyRace.starchild: Element.ice,
  };

  /// 종족이 조금 더 잘하는 능력치 (힘 · 체력 · 민첩 · 지능 중 하나에 +10%)
  static const Map<AllyRace, int> raceStat = {
    AllyRace.elf: 2,
    AllyRace.dwarf: 1,
    AllyRace.fairy: 3,
    AllyRace.dragonkin: 0,
    AllyRace.catfolk: 2,
    AllyRace.foxfolk: 3,
    AllyRace.merfolk: 1,
    AllyRace.starchild: 3,
  };

  /// 직업 스킬 4칸 (직업마다 같고 특성이 차이를 만듦)
  static List<AllySkillInfo> jobSkills(AllyJob j) => switch (j) {
        AllyJob.warrior => const [
            AllySkillInfo('내려베기', '큰 피해를 줘요', AllySkillKind.hit, power: 2.8),
            AllySkillInfo('함성', '잠시 자기 공격이 세져요', AllySkillKind.selfAtk, power: 1.5),
            AllySkillInfo('휩쓸기', '크게 휩쓸어 베어요', AllySkillKind.hit, power: 2.4),
            AllySkillInfo('결사의 일격', '체력이 낮을수록 아주 큰 피해를 줘요', AllySkillKind.lowHp, power: 2.5),
          ],
        AllyJob.archer => const [
            AllySkillInfo('조준 사격', '꼭 치명타로 맞혀요', AllySkillKind.crit, power: 1.6),
            AllySkillInfo('속사', '빠르게 두 번 쏴요', AllySkillKind.hits, power: 1.3, hits: 2),
            AllySkillInfo('덫 화살', '적을 한 턴 멈춰요', AllySkillKind.stun, power: 1.0),
            AllySkillInfo('별똥별 화살', '다치지 않은 적에게 아주 큰 피해를 줘요', AllySkillKind.fullHp, power: 4.0),
          ],
        AllyJob.mage => const [
            AllySkillInfo('속성 화살', '속성 피해를 줘요', AllySkillKind.element, power: 2.2),
            AllySkillInfo('마력 보호막', '다음 공격 한 번을 막아요', AllySkillKind.barrier),
            AllySkillInfo('속성 폭발', '그 속성에 약한 적에게 크게 터져요', AllySkillKind.weak, power: 3.5),
            AllySkillInfo('대마법', '큰 속성 피해를 줘요', AllySkillKind.element, power: 3.6),
          ],
        AllyJob.priest => const [
            AllySkillInfo('치유', '아군 하나를 회복해요', AllySkillKind.healOne, power: 0.30),
            AllySkillInfo('가호', '잠시 아군 모두 받는 피해가 줄어요', AllySkillKind.partyDef, power: 0.7),
            AllySkillInfo('정화', '나쁜 효과를 지워요', AllySkillKind.cleanse),
            AllySkillInfo('기적', '아군 모두 크게 회복하고 쓰러진 동료를 한 번 일으켜요', AllySkillKind.miracle, power: 0.40),
          ],
        AllyJob.rogue => const [
            AllySkillInfo('기습', '연달아 두 번 찔러요', AllySkillKind.hits, power: 1.3, hits: 2),
            AllySkillInfo('훔치기', '이기면 전리품이 하나 더 나와요', AllySkillKind.steal, power: 1.0),
            AllySkillInfo('독 바르기', '잠시 독이 퍼져요', AllySkillKind.poison, power: 0.04),
            AllySkillInfo('그림자 연격', '빠르게 다섯 번 베어요', AllySkillKind.hits, power: 0.8, hits: 5),
          ],
        AllyJob.knight => const [
            AllySkillInfo('방패 치기', '피해를 주고 적을 잠시 약하게 해요', AllySkillKind.breakDef, power: 1.5),
            AllySkillInfo('수호', '잠시 대신 맞아요', AllySkillKind.taunt),
            AllySkillInfo('도발', '잠시 받는 피해가 크게 줄고, 맞을 때마다 되받아쳐요', AllySkillKind.guardSelf, power: 0.4),
            AllySkillInfo('성기사의 맹세', '아군 모두 보호막을 두르고 잠시 되받아쳐요', AllySkillKind.oath),
          ],
      };

  /// 직업 임시 그림 자리 (그림이 오기 전 아이콘 색, ARGB)
  static const Map<AllyJob, int> jobColor = {
    AllyJob.warrior: 0xFFE06B4F,
    AllyJob.archer: 0xFF6FBF5A,
    AllyJob.mage: 0xFF7E7BF2,
    AllyJob.priest: 0xFFF2D27E,
    AllyJob.rogue: 0xFF8A8FA8,
    AllyJob.knight: 0xFF5FA8E8,
  };

  /// 특성 (1~2개)
  static const List<AllyTraitInfo> traits = [
    AllyTraitInfo('fire', '불을 잘 다룸', attack: 0.15, element: Element.fire),
    AllyTraitInfo('water', '물을 잘 다룸', attack: 0.15, element: Element.water),
    AllyTraitInfo('light', '빛을 잘 다룸', attack: 0.15, element: Element.light),
    AllyTraitInfo('sturdy', '튼튼함', hp: 0.12),
    AllyTraitInfo('strong', '힘이 셈', attack: 0.08),
    AllyTraitInfo('lucky', '운이 좋음', crit: 0.08),
    AllyTraitInfo('quick', '손이 빠름', charge: 1),
    AllyTraitInfo('healer', '치유의 손', heal: 0.25),
    AllyTraitInfo('ashHunter', '잿빛 사냥꾼', ash: 0.15),
    AllyTraitInfo('brave', '겁이 없음', attack: 0.05, hp: 0.05),
  ];

  static AllyTraitInfo? trait(String id) {
    for (final t in traits) {
      if (t.id == id) return t;
    }
    return null;
  }

  /// 무작위 이름 (바꿀 수 있음)
  static const List<String> names = [
    '라엘',
    '도린',
    '미르샤',
    '케인',
    '실바',
    '토르',
    '엘리나',
    '바스',
    '루카',
    '세린',
    '오웬',
    '나린',
    '피오',
    '하젤',
    '로웬',
    '카야',
    '테스',
    '유리엘',
    '보른',
    '시아',
    '레온',
    '아델',
    '밀로',
    '이브',
    '단테',
    '노아',
    '페른',
    '루나',
    '그렌',
    '에코',
  ];

  // ───────────── 「발드린 문지기」 장비 (지역 1 일반 장비 6부위)

  static const List<EquipBase> baldrinGear = [
    EquipBase.baldrinWeapon,
    EquipBase.baldrinHead,
    EquipBase.baldrinBody,
    EquipBase.baldrinHands,
    EquipBase.baldrinFeet,
    EquipBase.baldrinAcc,
  ];

  static const List<EquipBaseInfo> gearInfos = [
    EquipBaseInfo(
        id: EquipBase.baldrinWeapon,
        name: '발드린 문지기 장검',
        slot: EquipSlot.weapon,
        recipe: {},
        attack: 0.13,
        asset: 'equip_baldrinWeapon'),
    EquipBaseInfo(
        id: EquipBase.baldrinHead,
        name: '발드린 문지기 투구',
        slot: EquipSlot.head,
        recipe: {},
        reduce: 0.04,
        asset: 'equip_baldrinHead'),
    EquipBaseInfo(
        id: EquipBase.baldrinBody,
        name: '발드린 문지기 사슬 갑옷',
        slot: EquipSlot.body,
        recipe: {},
        reduce: 0.085,
        asset: 'equip_baldrinBody'),
    EquipBaseInfo(
        id: EquipBase.baldrinHands,
        name: '발드린 문지기 건틀릿',
        slot: EquipSlot.hands,
        recipe: {},
        reduce: 0.03,
        asset: 'equip_baldrinHands'),
    EquipBaseInfo(
        id: EquipBase.baldrinFeet,
        name: '발드린 문지기 장화',
        slot: EquipSlot.feet,
        recipe: {},
        reduce: 0.03,
        asset: 'equip_baldrinFeet'),
    EquipBaseInfo(
        id: EquipBase.baldrinAcc,
        name: '발드린 문지기 휘장',
        slot: EquipSlot.accessory,
        recipe: {},
        maxHp: 0.10,
        asset: 'equip_baldrinAcc'),
  ];

  static const String ticketImage = 'assets/images/item_recruitTicket.webp';
  static const String energyImage = 'assets/images/icon_journeyEnergy.webp';

  /// 주점 「동료」 탭 확률 공개 문장
  static List<String> odds() => [
        '종족 8가지는 모두 같은 확률이에요 (각 12.5%).',
        '직업 6가지도 모두 같은 확률이에요 (각 약 16.7%).',
        '별 등급: ★1 45% · ★2 30% · ★3 17% · ★4 7% · ★5 1%.',
        '능력치(힘 · 체력 · 민첩 · 지능)는 별마다 ★1 6~10 · ★2 8~12 · ★3 10~14 · ★4 12~16 · ★5 14~18 사이에서 하나씩 정해져요. 종족이 잘하는 능력치는 10% 더 높아요.',
        '특성은 1개(70%) 또는 2개(30%)가 붙어요. ★5는 늘 2개예요. 특성 10가지는 모두 같은 확률이에요.',
        '이름은 무작위로 붙고, 언제든 바꿀 수 있어요.',
      ];
}
