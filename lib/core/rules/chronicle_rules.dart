// 묶음 102 #531: 에르바르드 연대기 1~3편 (#277). 대사는 기획 문서 「아르카 에르바르드 연대기」 그대로.
//
// 틀: 5막 첫 편 「흑등 연맹의 귀환」 다음 이야기. 공성전과 떼어 혼자서도 진행 (열려 있으면 결과가 한 줄 덧붙음).
// 한 편 = 3장 · 약 2주. 장면 대화 → 목표(걸음 + 부탁 · 싸움 · 가공한 것 건네기) → 다음 장.
// 1편은 첫 편 3장 뒤 바로, 2 · 3편은 앞 편을 끝냈어야. 편마다 운영자 스위치로 연다 (닫힌 편은 「업데이트 때」).
import 'erbard_rules.dart';
import 'guild_rules.dart';
import 'materials.dart';
import 'monsters.dart';
import 'title_rules.dart';

/// 건네기 한 가지 (그 재료 · 「아무 젤리」)
class ChronGive {
  const ChronGive(this.key, this.label, this.count, {this.material, this.anyJelly = false});

  /// 저장 키 (그 장에서 하나)
  final String key;
  final String label;
  final int count;
  final MaterialId? material;

  /// 아무 젤리나 (슬라임 · 속성 젤리)
  final bool anyJelly;

  /// 이 재료로 낼 수 있는지
  bool accepts(MaterialId m) => anyJelly ? ChronicleRules.isJelly(m) : m == material;
}

/// 싸움 한 곳 (자리마다 한 판)
class ChronFight {
  const ChronFight(this.key, this.estate, this.foes, {this.label, this.piece = false});

  final String key;

  /// 에르바르드 영지 id (세기 배율 · 그림 자리)
  final String estate;

  /// 자리마다 몬스터 (null 이면 그 영지 야생 수비대)
  final List<MonsterId?> foes;

  /// 목표 한 줄에 쓰는 이름 (없으면 영지 이름)
  final String? label;

  /// 모두 깨면 장부 조각 하나
  final bool piece;

  int get slots => foes.length;
  String get name => label ?? ErbardRules.estate(estate)?.name ?? estate;
}

class ChronChapter {
  const ChronChapter(this.part, this.n, this.title,
      {required this.opening,
      this.ending,
      this.endNote,
      required this.goal,
      required this.steps,
      this.gives = const [],
      this.fights = const []});

  final int part;
  final int n;
  final String title;

  /// 장을 열 때 장면
  final Act4Scene opening;

  /// 목표를 다 하면 장면 (끝 줄). 대본에 끝 대사가 없는 장은 null — 「다음 장으로」를 누르면 [endNote] 한 줄
  final Act4Scene? ending;
  final String? endNote;

  /// 일지 한 줄 (숫자 없이)
  final String goal;

  /// 장을 연 뒤 걸음 (숨은 값)
  final int steps;
  final List<ChronGive> gives;
  final List<ChronFight> fights;

  String get id => 'c$part$n';
}

class ChronPart {
  const ChronPart(this.n, this.title, this.chapters,
      {required this.titleId, required this.gold, required this.seals, this.ledger = false, this.charm = false});

  final int n;
  final String title;
  final List<ChronChapter> chapters;

  /// 끝내면 받는 것
  final TitleId titleId;
  final int gold;
  final int seals;

  /// 2편: 아이템 「흑등의 장부」 (가방 기타 · 읽으면 대사)
  final bool ledger;

  /// 3편: 브리타가 만든 흑철 단계 장신구 (추가 능력 2)
  final bool charm;
}

abstract final class ChronicleRules {
  static const String map = ErbardRules.mapImage;
  static const String sceneBell = 'assets/images/scene_chron1_bell.webp';
  static const String sceneLedger = 'assets/images/scene_chron2_ledger.webp';
  static const String sceneForge = 'assets/images/scene_chron3_forge.webp';
  static const String ledgerImage = 'assets/images/item_blackLedger.webp';
  static const String pieceImage = 'assets/images/item_ledgerPiece.webp';

  /// 닫힌 편 · 다 끝낸 뒤 한 줄
  static const String teaser = '다음 이야기는 업데이트 때 이어져요';
  static const String endLine = '에르바르드의 이야기는 업데이트 때 이어져요';
  static const String nextHint = '카스파르의 셈은 아직 끝나지 않았어요';

  /// 처음에 열려 있는 편 (서버 운영자 스위치를 받기 전)
  static const Set<int> defaultOpen = {1};

  /// 걸리는 날 셈에 쓰는 보통 사람 하루 걸음 (보고용)
  static const int typicalDaySteps = 3500;

  static const List<MaterialId> jellies = [
    MaterialId.slimeJelly, MaterialId.fireJelly, MaterialId.waterJelly, MaterialId.windJelly,
    MaterialId.mudJelly, MaterialId.lightJelly, MaterialId.darkJelly, MaterialId.iceJelly,
    MaterialId.thunderJelly, MaterialId.metalJelly, MaterialId.poisonJelly,
  ];
  static bool isJelly(MaterialId m) => jellies.contains(m);

  // ───────────── 1편 「종이 다시 울리면」 — 솔레안 평원 · 오델

  static const ChronChapter c11 = ChronChapter(1, 1, '돌아온 사람들',
      opening: Act4Scene('c11a', '종루 마을', map, [
        ('odel', '허, 손님이 다 오는군. 이 마을엔 종소리가 끊긴 지 오래라네.'),
        ('odel', '검은 등불 단 사람들이 땅 문서를 하나씩 사 갔지. 사람들은 하나둘 떠났고.'),
        ('lian', '그럼 돌아오게 하면 되죠. 우리가 길을 열었잖아요.'),
      ]),
      ending: Act4Scene('c11z', '종루 마을', map, [
        ('odel', '집마다 연기가 오르니 이제야 마을 같구먼.'),
      ]),
      goal: '걸으며 오델의 부탁을 들어줘요 (지붕 · 아픈 아이 · 등잔 기름)',
      steps: 10000,
      gives: [
        ChronGive('wood', '단단한 나무', 3, material: MaterialId.hardWood),
        ChronGive('extract', '약초 진액', 2, material: MaterialId.herbExtract),
        ChronGive('jelly', '아무 젤리', 5, anyJelly: true),
      ]);

  static const ChronChapter c12 = ChronChapter(1, 2, '다리 위의 통행세',
      opening: Act4Scene('c12a', '순례자 다리', map, [
        ('odel', '돌아오던 사람들이 다리에서 막혔다네. 흑등 사람들이 다리를 지나려면 값을 내라더군.'),
        ('barkan', '허허, 다리에 값을 매기다니. 카스파르 녀석 솜씨일세.'),
      ]),
      ending: Act4Scene('c12z', '순례자 다리', map, [
        ('lian', '다리는 모두의 길이에요. 값은 없어요.'),
      ]),
      goal: '걸어서 순례자 다리로 가 흑등 검문소 세 자리를 깨요',
      steps: 15000,
      fights: [
        ChronFight('bridge', 'sol_pilgrim', [MonsterId.blackGuard, MonsterId.blackGuard, MonsterId.blackCaptain],
            label: '순례자 다리 흑등 검문소'),
      ]);

  static const ChronChapter c13 = ChronChapter(1, 3, '첫 종소리',
      opening: Act4Scene('c13a', '종루', map, [
        ('odel', '종을 다시 달아야 하는데, 종을 거는 쇠고리가 다 삭았어.'),
        ('sera', '쇠는 대장간에서 만들면 된다. 사람은 이미 모였고.'),
      ]),
      ending: Act4Scene('c13z', '종루', sceneBell, [
        ('odel', '들리나? 이게 종루 마을의 소리라네.'),
        ('kaspar', '종소리에도 값이 있지요. 오늘은 외상으로 해 두겠습니다.'),
      ]),
      goal: '걸으며 철 주괴를 만들어 오델에게 건네요',
      steps: 10000,
      gives: [ChronGive('ingot', '철 주괴', 3, material: MaterialId.ironIngot)]);

  /// 공성전이 열려 있고 우리 길드가 솔레안 영지를 가졌으면 1편 끝에 덧붙는 한 줄
  static const (String, String) bellGuildLine = ('odel', '깃발 아래 사람들이 지켜 준다니 든든하구먼.');

  // ───────────── 2편 「흑등의 장부」 — 카스파르

  static const ChronChapter c21 = ChronChapter(2, 1, '흩어진 장부',
      opening: Act4Scene('c21a', '버섯 골짜기', map, [
        ('lian', '상단 수레가 뒤집혀 있어요… 흑등 깃발이에요.'),
        ('barkan', '장부가 찢겨 있구먼. 상인이 장부를 버리고 갈 리가 없는데.'),
      ]),
      ending: Act4Scene('c21z', '버섯 골짜기', map, [
        ('barkan', '숫자 옆에 등불 그림이 있네. 이건 금화 셈이 아닐세.'),
      ]),
      goal: '걸어서 버섯 골짜기 야생 수비대 두 자리를 깨고 장부 조각을 찾아요',
      steps: 10000,
      fights: [
        ChronFight('mushroom', 'sil_mushroom', [null, null], label: '버섯 골짜기 야생 수비대', piece: true),
      ]);

  /// 2편 2장 거점 셋 (우리 길드 영지면 싸움 없이 조각)
  static const List<String> strongholds = ['sol_silver', 'dor_bronze', 'sil_vine'];

  static const ChronChapter c22 = ChronChapter(2, 2, '세 거점',
      opening: Act4Scene('c22a', '왕성이 보이는 언덕', map, [
        ('sera', '나머지 조각은 흑등 거점에 있을 거다. 은방패 · 청동문 · 덩굴 다리.'),
      ]),
      endNote: '장부 조각 네 개가 모였어요',
      goal: '걸으며 흑등 거점 세 곳(은방패 요새 · 청동문 관문 · 덩굴 다리)에서 장부 조각을 모아요',
      steps: 15000,
      fights: [
        ChronFight('silver', 'sol_silver', [MonsterId.blackGuard, MonsterId.blackCaptain], piece: true),
        ChronFight('bronze', 'dor_bronze', [MonsterId.blackGuard, MonsterId.blackCaptain], piece: true),
        ChronFight('vine', 'sil_vine', [MonsterId.blackGuard, MonsterId.blackCaptain], piece: true),
      ]);

  /// 3장 장면 · 「흑등의 장부」를 읽으면 나오는 대사
  static const List<(String, String)> ledgerLines = [
    ('barkan', '잊힌 왕국들이… 다섯 등불을 담보로 빚을 졌다는구먼.'),
    ('lian', '그럼 카스파르가 등불 빛을 병에 담아 간 게…'),
    ('kaspar', '빚은 사라지지 않습니다. 잊혔을 뿐이지요.'),
    ('kaspar', '저는 그저 값을 받으러 왔을 뿐입니다. 셈이 끝나면 다시 뵙지요.'),
  ];

  static const ChronChapter c23 = ChronChapter(2, 3, '잊힌 빚',
      opening: Act4Scene('c23a', '촛불 아래', sceneLedger, ledgerLines),
      endNote: nextHint,
      goal: '걸어서 왕성 앞 흑등 지휘관을 이겨요',
      steps: 10000,
      fights: [
        ChronFight('royal', 'royal', [MonsterId.blackCaptain], label: '왕성 앞 흑등 지휘관'),
      ]);

  // ───────────── 3편 「잿불 대장간의 겨울」 — 이그나르 화산 · 브리타

  static const ChronChapter c31 = ChronChapter(3, 1, '꺼져 가는 화로',
      opening: Act4Scene('c31a', '잿불 대장간 마을', map, [
        ('brita', '화산 마을에 눈이라니! 화로가 꺼지면 다 얼어붙어요.'),
        ('brita', '석탄이요? 흑등 사람들이 전부 사 갔어요. 값을 세 배로 부르더라고요.'),
      ]),
      ending: Act4Scene('c31z', '잿불 대장간 마을', map, [
        ('brita', '버틸 만큼은 됐어요. 그래도 큰 화로는 석탄이 있어야 해요.'),
      ]),
      goal: '걸으며 브리타의 부탁을 들어줘요 (장작 · 불씨 · 풀무 가죽)',
      steps: 10000,
      gives: [
        ChronGive('wood', '단단한 나무', 5, material: MaterialId.hardWood),
        ChronGive('fire', '불꽃 젤리', 5, material: MaterialId.fireJelly),
        ChronGive('leather', '무두질한 가죽', 2, material: MaterialId.tannedLeather),
      ]);

  static const ChronChapter c32 = ChronChapter(3, 2, '흑요석 성문의 창고',
      opening: Act4Scene('c32a', '흑요석 성문', map, [
        ('sera', '사재기한 석탄은 흑요석 성문 창고에 있다. 흑등 거점이지.'),
        ('lian', '훔치는 게 아니라 돌려받는 거예요. 원래 마을 거니까.'),
      ]),
      endNote: '석탄 수레를 끌고 마을로 가요',
      goal: '걸어서 흑요석 성문 흑등 수비대 세 자리를 깨요',
      steps: 15000,
      fights: [
        ChronFight('gate', 'ign_gate', [MonsterId.blackGuard, MonsterId.blackGuard, MonsterId.blackCaptain],
            label: '흑요석 성문 흑등 수비대'),
      ]);

  static const ChronChapter c33 = ChronChapter(3, 3, '다시 지핀 불',
      opening: Act4Scene('c33a', '눈 내리는 밤', sceneForge, [
        ('brita', '하나, 둘, 셋 — 풀무!'),
        ('sera', '성은 사람으로 지킨다 했지. 마을도 그렇다.'),
        ('brita', '이 불로 처음 만드는 건 당신 거예요. 약속!'),
      ]),
      endNote: endLine,
      goal: '걸으며 흑철 주괴를 만들어 브리타에게 건네요',
      steps: 10000,
      gives: [ChronGive('ingot', '흑철 주괴', 1, material: MaterialId.darkIronIngot)]);

  static const List<ChronPart> parts = [
    ChronPart(1, '종이 다시 울리면', [c11, c12, c13], titleId: TitleId.chronBell, gold: 1200, seals: 20),
    ChronPart(2, '흑등의 장부', [c21, c22, c23], titleId: TitleId.chronLedger, gold: 1500, seals: 25, ledger: true),
    ChronPart(3, '잿불 대장간의 겨울', [c31, c32, c33], titleId: TitleId.chronForge, gold: 1800, seals: 30, charm: true),
  ];

  static ChronPart part(int n) => parts[(n - 1).clamp(0, parts.length - 1)];
  static ChronChapter chapter(int part, int n) => ChronicleRules.part(part).chapters[(n - 1).clamp(0, 2)];

  /// 장마다 걸음 합 (보고용)
  static int partSteps(int n) => part(n).chapters.fold(0, (s, c) => s + c.steps);

  /// 장부 조각 모두 (2편: 1장 1 + 2장 3)
  static const int ledgerPieces = 4;

  /// 싸움 세기 (야생 수비대와 같은 셈, 숨은 값)
  static const double fightMult = 1.0;
}
