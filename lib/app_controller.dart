import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'app_config.dart';
import 'core/format.dart';
import 'core/geo/geo.dart';
import 'core/geo/route_grid.dart';
import 'core/models/act2_state.dart';
import 'core/models/alchemy_state.dart';
import 'core/models/armory.dart';
import 'core/models/bag_state.dart';
import 'core/models/board_state.dart';
import 'core/models/daily_record.dart';
import 'core/models/garden_state.dart';
import 'core/models/highland_state.dart';
import 'core/models/tavern_state.dart';
import 'core/models/building_state.dart';
import 'core/models/consent_state.dart';
import 'core/models/party_state.dart';
import 'core/models/act3_state.dart';
import 'core/models/act4_state.dart';
import 'core/models/act5_state.dart';
import 'core/models/chronicle_state.dart';
import 'core/models/gather_state.dart';
import 'core/models/drive_state.dart';
import 'core/models/harvest_state.dart';
import 'core/models/job_state.dart';
import 'core/models/mail_state.dart';
import 'core/models/mastery_state.dart';
import 'core/models/npc_state.dart';
import 'core/models/pet_state.dart';
import 'core/models/player_state.dart';
import 'core/models/stat_alloc.dart';
import 'core/models/training_state.dart';
import 'core/models/vitals.dart';
import 'core/rules/rules.dart';
import 'data/cloud/arca_api.dart';
import 'data/cloud/backup_scrub.dart';
import 'data/cloud/backup_server.dart';
import 'data/cloud/cloud_auth.dart';
import 'data/health/health_source.dart';
import 'data/location/location_source.dart';
import 'data/mail/mail_source.dart';
import 'data/notify/notifier.dart';
import 'data/route/route_tile_source.dart';
import 'data/storage/record_store.dart';
import 'features/bulssi/bulssi_lines.dart';
import 'features/bulssi/bulssi_mood.dart';
import 'features/map/ansan_area.dart';
import 'features/map/korea_area.dart';
import 'data/sound/bgm.dart';
import 'data/sound/sfx.dart';
import 'features/status/demo_data.dart';

part 'controller/act2.dart';
part 'controller/act3.dart';
part 'controller/act3_region.dart';
part 'controller/act3_regions.dart';
part 'controller/act4.dart';
part 'controller/act5.dart';
part 'controller/chronicle.dart';
part 'controller/ads.dart';
part 'controller/alchemy.dart';
part 'controller/bag_hold.dart';
part 'controller/cloud.dart';
part 'controller/battle.dart';
part 'controller/board.dart';
part 'controller/inquiry.dart';
part 'controller/legal.dart';
part 'controller/party.dart';
part 'controller/buildings.dart';
part 'controller/drive.dart';
part 'controller/expedition.dart';
part 'controller/fair.dart';
part 'controller/explore.dart';
part 'controller/garden.dart';
part 'controller/gather.dart';
part 'controller/harvest.dart';
part 'controller/hero_pets.dart';
part 'controller/highland.dart';
part 'controller/jobs.dart';
part 'controller/jobs57.dart';
part 'controller/mail.dart';
part 'controller/market.dart';
part 'controller/mastery.dart';
part 'controller/npc.dart';
part 'controller/npc_small.dart';
part 'controller/pets.dart';
part 'controller/pet_evo.dart';
part 'controller/settings.dart';
part 'controller/shop_bag.dart';
part 'controller/tavern.dart';
part 'controller/smithy.dart';
part 'controller/spot_trips.dart';
part 'controller/bag_view.dart';
part 'controller/stats.dart';
part 'controller/training.dart';
part 'controller/tutorial.dart';
part 'controller/village.dart';
part 'controller/vitals.dart';
part 'controller/walk_rewards.dart';
part 'controller/estate_dev.dart';
part 'controller/chat.dart';
part 'controller/avatar.dart';
part 'controller/jobs_skills.dart';
part 'controller/jobs_battle.dart';
part 'controller/act3_allies.dart';
part 'controller/act3_fights.dart';
part 'controller/startup.dart';
part 'controller/results.dart';

/// 저장소 · 건강 앱 · 화면을 잇는 앱의 중심.
///
/// 앱을 열 때마다 [sync] 로 오늘(과 어제 마감) 걸음을 건강 앱에서 읽어
/// 하루 기록에 반영하고 저장한다. 게임 안에서 생긴 기록(던전 등)은 그대로 둔다.
/// HP · 정령 MP · 여관 휴식 · 정령 원정은 [Vitals] 로 따로 저장한다.
class AppController extends ChangeNotifier {
  AppController({
    required this.store,
    required this.health,
    this.location,
    this.notifier,
    this.roads,
    this.exclusions,
    this.area = KoreaArea.area,
    this.fallbackCenter = AnsanArea.center,
    this.stepGoal = RuleConstants.defaultStepGoal,
    DateTime Function()? clock,
    math.Random? random,
  })  : _clock = clock ?? DateTime.now,
        _random = random ?? math.Random();

  /// 건강 앱 없이 2주치 예시 기록으로 화면을 보는 모드
  factory AppController.demo({DateTime Function()? clock}) {
    final now = (clock ?? DateTime.now)();
    return AppController(
      store: InMemoryRecordStore(
        profile: const PlayerProfile(name: '하루'),
        // 예시 모드는 처음부터 레벨업 연출이 뜨지 않도록 확인한 레벨을 비워 둔다
        history: DemoData.twoWeeks(today: now),
        // 예시 모드는 Lv.14라 정령과 이미 헤어지고 부엉이와 함께한다 (11-11 #37)
        json: {
          'pets': DemoData.pets(today: now).toJson(),
          // 예시 모드는 채집 도구를 이미 가졌다 (묶음 22)
          'harvest': {'granted': true},
          // 묶음 31: 예시 모드는 스킬 페이지 안내를 이미 본 것으로
          'jobs': {
            'v31': true,
            'pageOpen': true,
            'pageIntro': true,
            'masteryShown': {for (final m in Mastery.values) m.name: 4},
          },
          // 묶음 34: 예시 모드는 잿빛 틈 한마디를 이미 들은 것으로
          'act2': {'announced': 6},
          // 묶음 35: 예시 모드는 마을 소개·쉼터 카드를 본 것으로 (넓은 마을 미리 보기는 켬)
          'village': {
            'seen': ['intro', 'farewell', 'shelterCard', 'trainingCard', 'gardenCard'],
          },
        },
      ),
      health: FakeHealthSource(granted: false),
      stepGoal: 8000, // 예시 기록과 같은 목표
      clock: clock,
    )
      ..walkEvents = false // 예시 모드는 걸음 주머니·길가 알림을 띄우지 않는다
      ..villagePreviewWide = true // 묶음 35: 시설 12곳부터의 넓은 마을을 미리 보기
      ..quietTitles = true; // 예시 모드는 처음 칭호들을 축하 창 대신 띠로
  }

  final RecordStore store;
  final HealthSource health;

  /// 위치 (없으면 지도 탐험 없이 동작)
  final LocationSource? location;

  /// 휴대폰 알림 (없으면 앱 안에서만 알려 준다)
  final Notifier? notifier;

  /// 큰길·철로 격자. 있으면 필드 몬스터가 차도·철로 위에 나오지 않는다 (지금은 안산만).
  RoadMask? roads;

  /// 장소 종류 격자 (묶음 13 C7, OSM). 없으면 채집 자리를 고르게, 배경은 기본
  PlaceGrid? lands;

  /// 그 자리의 장소 종류 (격자가 없으면 null)
  LandKind? landAt(GeoPoint p) => lands?.kindAt(p);

  /// 전국 제외 구역 (학교·병원·묘지 둘레). 그 안에는 몬스터를 두지 않는다.
  ExclusionIndex? exclusions;

  /// 원정 길 조각 (11-11 #42). 없으면 원정은 직선으로 날아간다.
  RouteTileSource routeTiles = const NoRouteTiles();

  /// 묶음 55 #245: 로그인 · 기록 백업 · 서버 시간 (Firebase 설정이 없는 빌드 · 테스트는 null)
  CloudAuth? cloudAuth;
  BackupServer? backupServer;
  ServerClock? serverClock;

  /// 묶음 56: 아르카 서버 (파티 · 문의). Firebase 설정이 없는 빌드 · 테스트는 null
  ArcaApi? arcaApi;

  /// 묶음 57: 처음 시작 · 바뀐 약관 동의 창을 띄울지 (앱은 켬, 시험은 필요할 때만)
  bool consentGate = false;

  /// 묶음 57: 방금 끝난 필드 전투 (전리품 하나 더 · 금화)
  Battle? _lootBattle;

  /// 묶음 57: 방금 잡은 몬스터가 그날 5번째 (한 번만 하는 한마디)
  bool _fifthLine = false;
  bool _wordsFetched = false;
  String? _pendingInvite;
  String? _pendingGuildInvite;
  int? _chestN;
  bool _chestTrap = false;
  ConsentState _consent = const ConsentState();
  PartyView? _partyView;
  PartyLocal _partyLocal = const PartyLocal();
  String? _partyError;
  bool _partyBusy = false;
  String? _partyNotice;

  /// 묶음 61 #250: 가짜 위치가 마지막으로 잡힌 때 · 띠를 보였는지 (이번 실행) · 최대 시간당 걸음 (잠깐 보관)
  DateTime? _mockAt;
  bool _mockBannerShown = false;
  bool _mockBannerPending = false;
  ({String day, DateTime at, int max})? _maxHourCache;

  /// 하루 기록에 남기는 「손으로 입력한 걸음」 (함께하는 기능에서만 뺌)
  /// 묶음 90 #446: 원정 보상 두 배 광고 하루 횟수
  static const int expeditionDoublePerDay = 5;

  static const manualStepsKey = 'manualSteps';
  DateTime? _partyPingAt;

  /// 서버 기록으로 바꾼 뒤 앱을 처음부터 다시 띄움 (main 이 정함, 없으면 그 자리에서 다시 읽음)
  Future<void> Function()? onRestored;
  CloudState _cloud = const CloudState();

  /// 묶음 53: 지금 하는 3막 싸움 · 주민 대화 횟수 (앱을 켠 동안)
  A3Enc? _a3Enc;
  final Map<String, int> _a3Talk = {};
  // 묶음 58: 거래소 · 심층 순위
  bool _marketBusy = false;
  String? _marketError;

  /// 묶음 65: 공성전 알림을 보인 것 (이 휴대폰만)
  // 묶음 68 #275: 대화 · 친구
  ChatMe? _chatMe;
  String? _chatError;
  String? _chatOpenRoom;
  String? _pendingFriendCode;
  final Map<String, List<ChatLine>> _chatLines = {};
  final Set<String> _chatMoreRooms = {};

  // 묶음 65 #255: 영지 관리
  EstateDevView? _estateDev;

  // 묶음 65 #252: 걸음 보상 한 줄 (잠깐만 보임)
  String? _walkLine;
  DateTime? _walkLineAt;

  final Set<String> _siegeSeen = {};
  bool _siegeSeenLoaded = false;

  /// 묶음 61: 거래 지갑 금화 (서버가 들고 있음, 마지막으로 받은 값)
  int? _walletGold;
  Region? _deepRegion;
  bool _cloudBusy = false;
  BackupInfo? _serverChoice;

  /// 앱을 새 기록으로 다시 띄울 때 예전 컨트롤러를 멈춘다 (위치 구독 끊기)
  void retire() {
    _locationSub?.cancel();
    _locationSub = null;
  }

  /// 위치를 아직 모를 때 몬스터를 둘 자리 (예시·테스트용, 실제 앱은 null)
  final GeoPoint? fallbackCenter;

  /// 하루 걸음 목표. 모든 각성자에게 같다 (2026-11-09 결정, 설정에서 바꾸지 않음).
  /// 일일 퀘스트 'N보 걷기', 목표 달성 보너스 열쇠, '끈기의 여행자' 칭호가 이 값을 쓴다.
  final int stepGoal;

  /// 탐험 지역 (11-10부터 전국, 장소는 없음)
  final ExploreArea area;
  final DateTime Function() _clock;

  /// 전투의 피해량 흔들림 (테스트에서는 고정 시드)
  final math.Random _random;

  bool _locationGranted = false;
  LocationFix? _lastFix;
  StreamSubscription<LocationFix>? _locationSub;

  LocationFix? get lastFix => _lastFix;

  /// 지금까지 한 번이라도 방문한 장소 id
  Set<String> get everVisitedPlaceIds =>
      {for (final r in _history) ...r.visitedPlaceIds};

  PlayerProfile _profile = const PlayerProfile(name: '각성자');

  /// 시험·캡처용: 남녀 모습만 바꿔 본다 (저장하지 않음)
  @visibleForTesting
  void debugLook(HeroLook look) {
    _profile = _profile.copyWith(look: look);
    notifyListeners();
  }
  List<DailyRecord> _history = [];
  bool _ready = false;
  bool _needsAwakening = false;
  bool _healthGranted = false;

  bool get ready => _ready;

  /// 처음 실행이라 각성 화면(이름·외형)을 보여 줘야 하는지
  bool get needsAwakening => _needsAwakening;
  bool get healthGranted => _healthGranted;
  PlayerProfile get profile => _profile;
  List<DailyRecord> get history => List.unmodifiable(_history);

  /// 묶음 84 #400: 기록(history)으로 셈한 내 상태는 기록 목록이 바뀔 때만 다시 셈한다.
  /// 예전엔 부를 때마다 모든 날을 처음부터 다시 셈해서(날마다 주간 의뢰까지), 기록이 쌓일수록
  /// 화면 한 번 그릴 때 수십 ~ 수백 번 부르는 지도 · 탭이 점점 느려졌다.
  /// _history 는 언제나 통째로 바꿔 끼우므로(안을 고치지 않음) 같은 목록이면 같은 값.
  PlayerState get player {
    final cap = inTutorial ? LevelRules.totalExpToReach(2) - 1 : null;
    final m = _playerMemo;
    if (m != null &&
        identical(_playerMemoHistory, _history) &&
        _playerMemoCap == cap &&
        m.name == _profile.name) {
      return m;
    }
    playerBuilds++;
    final p = PlayerState.fromHistory(name: _profile.name, history: _history, expCap: cap);
    _playerMemo = p;
    _playerMemoHistory = _history;
    _playerMemoCap = cap;
    return p;
  }

  PlayerState? _playerMemo;
  List<DailyRecord>? _playerMemoHistory;
  int? _playerMemoCap;

  /// 내 상태를 새로 셈한 횟수 (시험 · 느려짐 확인)
  @visibleForTesting
  int playerBuilds = 0;

  /// 튜토리얼에서 모아 둔 경험치까지 센 값
  int get _fullExp {
    if (!inTutorial) return player.totalExp;
    if (identical(_fullExpHistory, _history) && _fullExpMemo != null) return _fullExpMemo!;
    _fullExpHistory = _history;
    return _fullExpMemo = PlayerState.fromHistory(name: _profile.name, history: _history).totalExp;
  }

  List<DailyRecord>? _fullExpHistory;
  int? _fullExpMemo;

  /// 대표 칭호 (고른 것이 없으면 자동)
  TitleId? get equippedTitle => TitleRules.equipped(player.titles,
      chosen: TitleRules.parse(_profile.equippedTitle));

  /// 대표 칭호를 고른다. 얻지 못한 칭호는 고를 수 없다.
  Future<bool> setEquippedTitle(TitleId id) async {
    if (!player.titles.contains(id)) return false;
    await updateProfile(_profile.copyWith(equippedTitle: id.name));
    return true;
  }

  // 칭호 얻음 알림 (11-11 #41)
  static const _titlesKey = 'titles';
  Set<TitleId> _seenTitles = {};

  /// 새로 얻었지만 아직 알려 주지 않은 칭호 (없으면 null)
  /// 여럿이면 높은 등급부터 (묶음 77 #351)
  TitleId? get newTitle {
    TitleId? best;
    for (final t in player.titles) {
      if (_seenTitles.contains(t)) continue;
      if (best == null || TitleRules.gradeOf(t).index > TitleRules.gradeOf(best).index) best = t;
    }
    return best;
  }

  /// 칭호 축하 창 대신 위쪽 띠로만 (예시 모드)
  bool quietTitles = false;

  /// 칭호 하나만 알린 것으로 (축하 연출을 하나씩, 11-11 #85)
  Future<void> acknowledgeTitle(TitleId t) async {
    _seenTitles = {..._seenTitles, t};
    await _saveSeenTitles();
    notifyListeners();
  }

  /// 전투 화면이 열려 있는 동안 칭호 축하 같은 큰 연출을 미룬다 (11-11 #85)
  /// 묶음 20 #160: 튜토리얼 중에도 모아 두었다가 끝난 뒤 #131 순서로
  bool get holdNotices => _holdNotices > 0 || inTutorial;
  int _holdNotices = 0;
  void holdNoticesWhile(bool on) {
    _holdNotices = (_holdNotices + (on ? 1 : -1)).clamp(0, 99);
    // 화면을 닫는 중(dispose)에 불릴 수 있어 한 박자 뒤에 알린다
    if (!on) Future<void>.microtask(notifyListeners);
  }

  Future<void> _saveSeenTitles() => _saveJson(_titlesKey, {
        'seen': [for (final t in _seenTitles) t.name],
        'listed': [for (final t in _listedTitles) t.name],
      });

  /// 프로필 칭호 목록에서 이미 보여 준 칭호 (묶음 26 #177: 처음 볼 때 한 번 빛남)
  Set<TitleId> _listedTitles = {};

  /// 얻은 칭호, 새로 얻은 것부터 (묶음 26 #177)
  List<TitleId> get titlesNewestFirst {
    final earned = player.titles;
    return [
      for (final t in earned)
        if (!_seenTitles.contains(t)) t,
      for (final t in _seenTitles.toList().reversed)
        if (earned.contains(t)) t,
    ];
  }

  /// 프로필 목록에서 아직 보여 주지 않은 칭호인지
  bool titleIsNewInList(TitleId t) => !_listedTitles.contains(t);

  /// 지금 얻은 칭호를 모두 보여 준 것으로
  Future<void> markTitlesListed() async {
    final earned = player.titles;
    if (earned.every(_listedTitles.contains)) return;
    _listedTitles = {..._listedTitles, ...earned};
    await _saveSeenTitles();
  }

  /// 확인하지 않은 레벨업. 없으면 null.
  ({int from, int to})? get pendingLevelUp {
    final seen = _profile.lastSeenLevel;
    final now = player.level.level;
    if (seen == null || now <= seen) return null;
    return (from: seen, to: now);
  }

  // 이용 연령 (11-11 #86): 만 14세 미만으로 확인되면 이용할 수 없다
  static const _ageKey = 'age';
  bool _ageBlocked = false;
  bool get ageBlocked => _ageBlocked;

  Future<void> blockForAge() async {
    _ageBlocked = true;
    await _saveJson(_ageKey, {'blocked': true});
    notifyListeners();
  }

  /// 시작하다 생긴 오류 (묶음 16 #124). 있으면 화면이 「다시 시도」를 보여 준다
  String? get startError => _startError;
  String? _startError;

  /// 읽지 못해 기본값으로 시작한 기록 이름 (나머지 기록은 그대로 지킨다)
  List<String> get loadIssues => List.unmodifiable(_loadIssues);
  final List<String> _loadIssues = [];

  /// 시작 (묶음 16 #124): 기록 하나를 못 읽어도 앱은 켜진다. 그래도 멈추면
  /// 무한 로딩 대신 「다시 시도」 화면 + 오류 기록
  Future<void> init() async {
    _startError = null;
    notifyListeners();
    try {
      await _init().timeout(const Duration(seconds: 40));
    } catch (e, st) {
      _startError = '$e';
      await _logStartError(e, st);
      notifyListeners();
    }
  }

  Future<void> _logStartError(Object e, StackTrace st) async {
    try {
      final old = await store.loadJson(_startErrorsKey);
      final list = [...((old?['list'] as List?) ?? const [])];
      list.add({
        'at': _clock().toIso8601String(),
        'error': '$e',
        'stack': st.toString().split('\n').take(8).join('\n'),
        'build': const String.fromEnvironment('APP_BUILD'),
      });
      while (list.length > 5) {
        list.removeAt(0);
      }
      await _saveJson(_startErrorsKey, {'list': list});
    } catch (_) {}
  }

  static const _startErrorsKey = 'startErrors';

  /// 저장 기록 하나를 읽는다. 틀린 기록이면 원본을 따로 남기고(지우지 않음) 기본값으로
  // ───────────── 묶음 82 #396: 켜는 중 「읽기 전 저장」 막이
  // 켜는 중(_startPlaying)에 아직 읽지 않은 기록을 저장하면 빈 기록으로 덮어써진다
  // (예: 첫 무기 표시가 마을 기록을 읽기 전에 돌아 마을 기록이 통째로 지워짐).
  // 아래 기록은 읽은 뒤에만 저장한다. 읽기 전 마을 표시는 모아 두었다가 읽은 뒤 합친다.
  bool _starting = false;
  final Set<String> _startLoaded = {};
  final List<String> _villagePending = [];

  /// 묶음 82 #383: 이번 실행에서 보여 주는 중인 안내 (저장은 이미 「봤음」)
  final Set<String> _tourHold = {};

  /// 묶음 82 #390: 두 번째부터의 새 잿빛 틈 소식 (띠로 한 번)
  AshAvatar? _riftNews;

  /// 묶음 82: 되살리기로 다시 채운 마을 표시 (보고 · 시험)
  List<String> revivedVillage = const [];
  static const Set<String> _lateKeys = {
    _masteryKey, _act2Key, _villageKey, _npcKey, _trainingKey, _gardenKey, _highlandKey,
    _tavernKey, _act3Key, _act4Key, _act5Key, _chronKey, _buildingsKey, _partyKey, _auraKey,
    _titlesKey, 'bagView', 'talkTurns',
  };

  /// 켜는 중인데 아직 읽지 않은 기록이면 true (저장하지 않음)
  bool _saveBlocked(String key) =>
      _starting && _lateKeys.contains(key) && !_startLoaded.contains(key);

  /// 막힌 저장 (시험에서 확인)
  final List<String> blockedSaves = [];

  Future<void> _saveJson(String key, Map<String, dynamic> json) async {
    if (_saveBlocked(key)) {
      blockedSaves.add(key);
      return;
    }
    await store.saveJson(key, json);
  }

  Future<Map<String, dynamic>?> _loadRaw(String key) async {
    try {
      return await store.loadJson(key);
    } finally {
      _startLoaded.add(key);
    }
  }

  Future<T> _load<T>(String key, T Function(Map<String, dynamic>) parse,
      T fallback) async {
    Map<String, dynamic>? raw;
    _startLoaded.add(key);
    try {
      raw = await store.loadJson(key);
      if (raw == null) return fallback;
      return parse(raw);
    } catch (e) {
      _loadIssues.add(key);
      try {
        if (raw != null) await store.saveJson('$key.broken', raw); // 망가진 기록 따로 (막지 않음)
      } catch (_) {}
      return fallback;
    }
  }

  Future<void> _init() async {
    _loadIssues.clear();
    // 묶음 55 #245: 로그인 상태 · 마지막 서버 시간 차이 (그 뒤 서버 시간을 새로 받음)
    await _loadCloud();
    await _loadConsent();
    unawaited(refreshServerTime());
    _ageBlocked = await _load(_ageKey, (j) => j['blocked'] == true, false);
    final saved = await store.loadProfile();
    if (saved == null) {
      // 처음 실행: 각성 화면에서 이름과 외형을 정한 뒤 시작한다
      _needsAwakening = true;
      _ready = true;
      notifyListeners();
      return;
    }
    _profile = saved;
    // 묶음 55: 서버 기록으로 바꾼 뒤 다시 읽을 때 (처음 화면이 아님)
    _needsAwakening = false;
    await _startPlaying();
  }

  /// 묶음 100 #520: 기력 · HP 저장은 차례로 — 늘 「지금」 _vitals 를 씀 (늦게 끝난 옛 저장이 새 것을 덮지 않게)
  /// (끝난 Future 에 잇지 않음 — 다른 Zone 에서 만든 컨트롤러도 멈추지 않게)
  Future<void>? _vitalsSaving;
  // ───────────── 오늘 기록 쓰기 줄 세우기 (묶음 23 #167)
  // 읽고-고치고-저장하는 일은 한 번에 하나씩. 안에서 다시 부르면 그대로 이어서 한다.
  static final Object _lockZoneKey = Object();
  Future<void> _lockTail = Future<void>.value();

  Future<T> _serial<T>(Future<T> Function() job) {
    if (Zone.current[_lockZoneKey] == this) return job();
    final prev = _lockTail;
    final done = Completer<void>();
    _lockTail = done.future;
    // 앞의 일이 오래 걸려도(멈춰도) 앱이 굳지 않게 15초 뒤에는 이어 간다
    return prev
        .timeout(const Duration(seconds: 15), onTimeout: () {})
        .then((_) => runZoned(() async {
              try {
                return await job();
              } finally {
                // 묶음 91 #454: 일이 끝날 때마다 가방이 칸을 넘지 않게 (넘친 것은 우편함으로)
                await _settleBagQuiet();
              }
            }, zoneValues: {_lockZoneKey: this}))
        .whenComplete(done.complete);
  }

  // ───────────────────────────────────────────── 설정

  /// 이름 바꾸기 가격 (11-11 #53): 처음 1번 무료, 그다음 금화 300
  static const int renameGold = 300;

  // ───────────────────────────────────────────── 탐험

  /// 위치 권한을 물어봤는지 (묶음 18 #148)
  bool _locationAsked = false;

  HuntReward _lastReward = const HuntReward();

  // ───────────── Lv.3~6 기능 안내 (묶음 19 #4-2)

  static const guideHuntId = 'guide-hunt';
  bool _guideHunt = false;

  // ───────────── 튜토리얼 (묶음 15 #104, Lv.1~2)

  static const _tutorialKey = 'tutorial';

  /// 방금 각성했는지 (연출은 이때만 보여 준다)
  bool _justAwakened = false;
  int _tutorial = 0;

  static const tutorialHuntId = 'tutorial-1';
  static const tutorialExpeditionId = 'tutorial-2';
  static bool isTutorialSpawn(String id) => id.startsWith('tutorial-');

  // ───────────────────────────── 레벨에 따라 여는 기능 (묶음 16 #141~#144)
  static const _gatesKey = 'gates';

  /// 이번 묶음 전부터 하던 사람: 열린 기능은 그대로 (잠그지 않음)
  bool _legacyGates = true;
  Set<String> _introsSeen = {};

  /// 초반(Lv.2~5) 내 둘레 몬스터 (묶음 25 #171): 그날 처음 위치를 잡은 곳
  // 숨은 숙련도 (묶음 27 #176)
  static const _masteryKey = 'mastery';
  MasteryState _mastery = const MasteryState();

  /// 직업 각성·새 MP·직업 스킬 (묶음 30 #55·#183)
  static const _jobsKey = 'jobs';
  JobState _jobs = const JobState();

  /// 순례자가 방금 숨은 물건을 찾았는지
  bool _jobFind = false;
  int _lastTreasureGold = 0;

  /// 방금 강화 실패가 무사했는지
  bool _lastEnhanceSafe = false;

  /// 묶음 32 #189: 예전 기록에서 한 번 센 속성 점수 · 마지막으로 알린 주 속성
  static const _auraKey = 'aura';
  Map<Element, double> _elementSeed = const {};
  String? _auraAnnounced;
  bool _masteryReady = false;
  (String, DateTime)? _shownMastery;

  static const _pinsKey = 'guidePins';
  String? _pinsDay;
  Map<String, GeoPoint> _pins = const {};
  /// 묶음 35 마을: 본 소개·한마디·만난 마을 사람·쉼터 ('village')
  static const _villageKey = 'village';
  Set<String> _village = {};
  Map<String, int> _npcVisits = {};

  /// 묶음 42 #226: 마을 사람 친해지기 · 부탁 · 사연 ('npc')
  static const _npcKey = 'npc';
  NpcState _npc = const NpcState();
  bool _npcReady = false;

  /// 묶음 43 #228: 훈련장 ('training')
  static const _trainingKey = 'training';
  TrainingState _training = const TrainingState();

  /// 묶음 48 #230: 약초밭 ('garden')
  static const _gardenKey = 'garden';
  GardenState _garden = const GardenState();

  /// 묶음 50 #146: 하이랜드 ('highland')
  static const _highlandKey = 'highland';
  HighlandState _highland = const HighlandState();

  /// 묶음 52 #243: 3막 ('act3')
  static const _act3Key = 'act3';

  /// 묶음 97 #486: 새 레벨 표로 한 번 옮겼는지
  static const _level97Key = 'level97';
  static const _level98Key = 'level98';
  Act3State _act3 = const Act3State();
  // 묶음 59 #246: 4막 · 길드
  static const _act4Key = 'act4';
  static const _act5Key = 'act5';
  Act5State _act5 = const Act5State();
  // 묶음 102 #531: 에르바르드 연대기
  static const _chronKey = 'chron';
  ChronicleState _chron = const ChronicleState();
  Set<int> _chronOpen = {...ChronicleRules.defaultOpen};
  _ChronFight? _chronFight;
  ErbardView? _erbardView;
  String? _erbardError;
  bool _erbardBusy = false;
  _ErbardFight? _erbardFight;
  String? _erbardHunt;
  Act4State _act4 = const Act4State();
  GuildView? _guildView;
  bool _guildBusy = false;
  String? _guildError;
  bool _raidGiant = false;
  List<({String id, String title, String body, DateTime from})> _notices = const [];
  Set<String> _noticeSeen = const {};
  String? _suspended;

  /// 묶음 51 #242: 주점 ('tavern')
  static const _tavernKey = 'tavern';
  TavernState _tavern = const TavernState();

  /// 묶음 54: 건물 레벨업 ('buildings')
  static const _buildingsKey = 'buildings';

  /// 묶음 56: 파티 ('party')
  static const _partyKey = 'party';
  BuildingState _buildings = const BuildingState();

  /// 마지막으로 예약한 섬 알림 때 (같으면 다시 예약하지 않음)
  DateTime? _skyNoticeAt;
  /// 묶음 83: 지금 층 판 (씨앗 · 층이 같으면 다시 만들지 않음)
  SkyBoard? _skyBoardMemo;
  String? _skyBoardKey;

  /// 방금 훈련을 마친 펫 이름 (위쪽 띠 한 번)
  String? _petTrainedNotice;

  /// 묶음 45 #232: 전용 퀘스트 다음 단계 한마디 (위쪽 띠 한 번)
  (Npc, String)? _relicStageNotice;

  /// 묶음 45 #231: 새 작은 부탁 (위쪽 띠 한 번)
  Npc? _smallNotice;

  /// 방금 꺼낸 직업 소식의 문장 그림 (묶음 35)
  String? _jobNoticeArt;

  /// 마을 그림을 넓게(좌우로 끌기) 미리 보기 — 예시 모드
  bool villagePreviewWide = false;

  /// 묶음 34 2막: 쓰러뜨린 분신 · 본체 단계 · 결말 · 그날 잿빛 틈
  static const _act2Key = 'act2';
  Act2State _act2 = const Act2State();
  bool _act2Ready = false;

  /// 묶음 99 #518: 길의 단서 셋이 다 모였을 때 큰 알림 한 번 · 호위에서 붙은 싸움 (이기면 금화)
  String? _roadFound;
  int? _cartAmbush;

  static const _nearKey = 'nearAnchor';
  String? _nearDay;
  GeoPoint? _nearAnchor;

  /// 한 번만 주는 선물을 받았는지 (묶음 23: 안내 기록과 따로, [Gift])
  static const _giftsKey = 'gifts';
  Set<String> _gifts = {};
  bool _hpTipShown = true;

  static const featureLevel = {
    Feature.stats: 2,
    Feature.smithy: 3,
    Feature.board: 4,
    Feature.harvest: 5,
    Feature.alchemy: 7,
    Feature.ore: 8,
    Feature.wood: 9,
    Feature.relic: 10,
  };

  /// 묶음 28 #181: 이 저장 방식으로 옮겼는지 (아니면 열 때 한 번 옮긴다)
  bool _gates28 = true;

  /// 업데이트 때 이미 Lv.7 이상이던 사람: 채집 자리를 모두 그대로 연다
  bool _harvestAll = false;

  /// 업데이트 때 이미 연금술 공방을 쓰던 사람: Lv.7 전이어도 열어 둔다
  bool _alchemyKept = false;

  /// 모은 예언 조각 수 (고대 유물, 0~3)
  static const _prophecyKey = 'prophecy';
  int _prophecy = 0;
  int? _lastProphecy;

  /// 안내가 지도에서 비출 채집 자리 (첫 물약 안내의 약초 덤불)
  String? _guideSpotId;

  /// 채집 안내 중이면 바로 옆에 꽃 자리 하나 (#143)
  bool _harvestTutorial = false;

  /// 원정 결과를 정하는 중 (동행 펫 사냥 경험치를 주지 않는다)
  bool _resolving = false;

  // ───────────────────────────────────────────── 가방 칸 (11-11 #48)

  static const _bagKey = 'bag';
  BagState _bag = const BagState();

  // ───────────── 보상형 광고 (묶음 15 #103). 숫자 규칙은 화면에 보이지 않는다

  /// 광고를 끝까지 보면 true. 앱이 채워 넣는다 (테스트·광고 없는 빌드는 null)
  Future<bool> Function(String placement)? watchAd;

  // 묶음 47 #240: 가방이 가득 찼을 때 (창을 띄울 차례 · 우편함에 맡긴 수)
  int _bagMailed = 0;

  /// 묶음 95 #482: 방금 망가진 동료 장비 알림
  final List<String> _allyBroken = [];

  /// 묶음 95 #479: 보통 전투 보상 중 가방에 못 들어간 것을 모으는 중 (null이면 우편함으로)
  Map<String, int>? _sinkMats;
  List<EquipItem>? _sinkEquips;

  /// 결과 창이 팔기 / 버리기를 기다리는 넘친 것 (보통 사냥 · 던전 · 3막 필드 · 하이랜드 보통 칸)
  BagRest? _battleRest;

  /// 고르지 않고 넘겨서 저절로 판 것 (띠를 띄우고 0으로)
  int _bagSoldN = 0;
  int _bagSoldGold = 0;

  /// 묶음 91 #454: 가방 칸이 줄어 우편함에 넣은 것 수 · 마지막으로 본 가방 · 맞추는 중
  int _bagShrunk = 0;
  Map<String, int>? _bagSnap;
  bool _settlingBag = false;
  bool _bagSettleQueued = false;

  // ───────────────────────────────────────────── 스탯 5종 (11-11 #50)

  static const _statsKey = 'stats';
  StatAlloc _alloc = const StatAlloc();

  static const _lifeLines = {
    StatKind.strength: '요즘 힘이 불끈불끈 솟는 것 같지 않아?',
    StatKind.agility: '어? 왠지 몸이 가벼워진 것 같아!',
    StatKind.intellect: '머리가 맑아진 느낌이야. 뭔가 더 잘 보여!',
    StatKind.vitality: '숨이 덜 차는 것 같아. 튼튼해졌나 봐!',
    StatKind.luck: '오늘따라 운이 좋은 것 같아!',
  };

  String? _shownLifeLine;

  // ───────────────────────────────────────────── 정령 이별 · 펫 (11-11 #37·#38)

  static const _petsKey = 'pets';
  PetState _pets = const PetState();

  bool _newEgg = false;

  /// 묶음 75 #320: 정령 · 마을 사람마다 다음에 보여 줄 대사 차례
  Map<String, int> _talkTurns = {};
  Map<String, int> get talkTurns => _talkTurns;
  Future<void> saveTalkTurns(Map<String, int> t) async {
    _talkTurns = {...t};
    await _saveJson('talkTurns', _talkTurns);
  }

  /// 묶음 75 #327: 방금 전투에서 얻은 알 등급 (결과 창에서 보여 줌)
  EggGrade? _battleEgg;

  /// 묶음 77 #337: 방금 필드 전투에서 얻은 몬스터 전용 장비 (결과 창에서 보여 줌)
  EquipItem? _battleMonGear;

  /// 묶음 75 #327: 가방이 가득해 의뢰 알을 우편함에 넣었는지
  bool _eggMailed = false;

  LetterInfo? _newLetter;

  // ───────────────────────────────────────────── 연금술 공방 (11-11 #57·#58)

  static const _alchemyKey = 'alchemy';
  AlchemyState _alc = const AlchemyState();

  final _consumed = Expando<bool>();

  /// 공방 물약을 전투 밖에서 마신다. 못 마시면 이유.
  ///
  /// 11-11 #74: 전투·속성·탐험 물약은 종류마다 하나씩 걸린다. 같은 종류를 또
  /// 마시면 새 물약으로 바뀐다. 회복·마나는 바로 듣는다.
  /// 마신 뒤 덧붙여 알려 줄 말 (예: 유인 물약을 같은 날 또 마셨을 때)
  String? drinkNote;

  // ───────────────────────────────────────────── 걸음 주머니 · 길가 · 상인 (11-11 #59)

  static const _gatherKey = 'gather';
  GatherState _gather = const GatherState();

  /// 걸음 주머니·길가의 발견·떠돌이 상인을 만들지 (예시 모드는 끔)
  bool walkEvents = true;

  bool _newPouch = false;

  static GeoPoint _merchantSpot(GeoPoint from, double meters, double angle) {
    const mPerDegLat = 111320.0;
    final dLat = meters * math.cos(angle) / mPerDegLat;
    final dLng = meters *
        math.sin(angle) /
        (mPerDegLat * math.cos(from.lat * math.pi / 180));
    return GeoPoint(from.lat + dLat, from.lng + dLng);
  }

  // 지도에서 보여 달라는 자리 (위쪽 띠를 눌렀을 때, 11-11 #84)
  GeoPoint? _mapFocus;

  // ───────────────────────────────────────────── 우편 (11-11 #65)

  static const _mailKey = 'mail';
  MailState _mail = const MailState();

  /// 운영 우편을 가져오는 곳 (1차: 앱에 담은 목록, 2차: 서버)
  List<MailSource> mailSources = const [AssetMailSource()];

  // ───────────────────────────────────────────── 승객 확인 (11-11 #61)

  static const _driveKey = 'drive';
  DriveState _drive = const DriveState();

  DateTime? _fastSince;
  DateTime? _slowSince;

  /// 마지막으로 움직인 때 (채집 미니게임은 멈춰 있어야 한다)
  DateTime? _lastMovingAt;

  // ───────────────────────────────────────────── 채집 (11-11 #56)

  static const _harvestKey = 'harvest';
  HarvestState _harvest = const HarvestState();

  String? _spotsKey;
  List<HarvestSpot> _spotsCache = const [];

  String? _lastRelicLore;

  // ───────────────────────────────────────────── 대장간 · 장비 (11-10 #27)

  static const _armoryKey = 'armory';
  Armory _armory = const Armory();

  // ───────────────────────────────────────────── 의뢰 게시판 (11-10 #26)

  static const _boardKey = 'board';
  BoardState _board = const BoardState();

  /// 오늘 떠 있는 긴급 의뢰 (아직 안 떴거나 없는 날은 null)
  ({
    ErrandTemplate quest,
    DateTime appearsAt,
    UrgentPrize prize,
    MaterialId rare,
  })? get urgent {
    final u = BoardRules.urgentFor(_clock());
    if (u == null || _clock().isBefore(u.appearsAt)) return null;
    return u;
  }

  // ───────────────────────────────────────────── HP · 정령 MP · 여관 · 정령 원정

  Vitals _vitals = const Vitals();

  bool _refreshing = false;

  bool _justRested = false;

  /// 묶음 81 #378: 가방 보기 기억 (null 이면 처음 — 지금 든 것은 새것으로 보지 않음)
  Map<String, dynamic>? _bagView;
  /// 묶음 81 #373: 여관 「가득 찼어요」 알림을 예약한 때 (자주 다시 예약하지 않게)
  DateTime? _innNotifyAt;

  // ───────────── 전투 손맛 설정 (11-11 #75): 진동 · 효과음 · 2배속 · 첫 중독 안내

  static const _feelKey = 'feel';
  bool _vibrate = true;

  /// 묶음 90 #448: 화면 흔들림 (설정, 기본 켬)
  bool _shake = true;
  bool _sound = true;
  bool _bgm = true;
  double _bgmVol = Bgm.defaultVolume;
  double _sfxVol = 1.0;
  bool _fastBattle = false;
  bool _poisonTipSeen = false;
  bool _petCodexSeen = false;
  bool _petCodexAnnounced = false;
  // 묶음 70 #293: 도감에서 본 칸 · 위쪽 띠로 알린 칸 ('m:<몬스터>' / 'p:<펫>'). null = 아직 셈 전
  Set<String>? _codexSeen;
  Set<String>? _codexAnnounced;

  /// 맞춤형 광고 허용 (묶음 15 #103). null = 아직 묻지 않음 → 처음 광고 볼 때 묻는다
  bool? _adPersonal;

  // ───────────── 패배의 벌 · 지친 상태 (11-11 #75)

  static const _tiredKey = 'tired';
  DateTime? _tiredUntil;

  /// 정령(펫)의 한마디
  static const tiredLine = '오늘은 좀 쉬어야겠어. 여관에 들르자.';

  // ───────────── 정령 원정

  final _routes = <String, ExpeditionRoute>{};
  final _routeJobs = <String, Future<ExpeditionRoute>>{};

  @override
  void dispose() {
    _locationSub?.cancel();
    super.dispose();
  }

  /// 나눈 파일(lib/controller)에서 화면에 알릴 때
  /// 가방 맞춤 없이 바로 알림 (켜는 중 · 레벨업 회복)
  void _notifyRaw() => notifyListeners();

  void _notify() {
    // 묶음 91 #454: 잠금 밖에서 가방이 칸을 넘었으면 곧 맞춘다 (잠금 안이면 일이 끝날 때 맞춤)
    if (_ready && !_bagSettleQueued && !_settlingBag && Zone.current[_lockZoneKey] != this) {
      try {
        if (bagUsed > bagCapacity) {
          _bagSettleQueued = true;
          _serial(() async {}).whenComplete(() => _bagSettleQueued = false);
        }
      } catch (_) {}
    }
    notifyListeners();
  }
}
