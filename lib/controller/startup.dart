part of '../app_controller.dart';

extension StartupOps on AppController {
  /// 각성 화면에서 '깨어나기'를 눌렀을 때
  Future<void> awaken({
    required String name,
    required HeroLook look,
    SpiritKind spirit = SpiritKind.fire,
    String? spiritName,
  }) async {
    final sn = spiritName?.trim();
    _profile = PlayerProfile(
      name: name.trim(),
      look: look,
      lastSeenLevel: 1,
      spiritKind: spirit,
      spiritName: sn == null || sn.isEmpty ? spirit.defaultName : sn,
    );
    _vitals = const Vitals(); // 처음 각성은 HP·기력 가득
    await store.saveProfile(_profile);
    // 새로 시작하는 사람만 Lv.1~2 튜토리얼 (기존 사용자는 그대로)
    if (player.level.level < 2 && player.history.every((d) => d.fieldMonstersPurified == 0)) {
      // 지도가 이세계로 물드는 연출부터
      await _setTutorial(TutorialStep.intro);
      _justAwakened = true;
      // ~ 새로 시작하는 사람만 레벨에 따라 기능이 열린다
      await _saveJson(AppController._gatesKey, {'legacy': false, 'seen': <String>[]});
    }
    _needsAwakening = false;
    await _startPlaying();
  }

  /// 레벨 업하면 HP·정령(펫) MP를 가득 채우고 지친 상태를 푼다 .
  /// 레벨 업 창을 띄울 때 한 번 부른다(여러 레벨이 한꺼번에 올라도 한 번).
  /// 전투 중에는 부르지 않는다: 창은 전투·결과 화면을 닫은 뒤에 뜬다.
  /// 채우기 전 값을 돌려준다 (막대가 차오르는 연출용).
  Future<({int hp, int maxHp, int mp, int mpMax})> levelUpHeal() async {
    final before = (hp: hp, maxHp: maxHp, mp: mp, mpMax: mpMax);
    // 새로 만들지 않고 HP · 기력만 바꿈 (원정 · 잿빛 틈 · 여관 진행 · 나침반 등은 그대로)
    _mpWhy = 'levelUp';
    _vitals = _vitals.copyWith(hp: maxHp, lastMaxHp: maxHp, mp: mpMax, mpAt: _clock());
    await _saveVitals();
    await _fillJobMp(); // 새 MP도 가득
    if (_tiredUntil != null) await _setTired(null);
    _notifyRaw();
    return before;
  }

  /// #566 기력이 바뀔 때마다 짧게 남김 (마지막 40개 · 백업에 함께 올라가 원인을 볼 수 있게)
  void _logMpChange() {
    final to = _vitals.mp;
    final from = _mpLogged;
    _mpLogged = to;
    final why = _mpWhy;
    _mpWhy = '';
    if (from == null || to == null || from == to) return;
    final entry = {
      'at': _clock().toIso8601String(),
      'from': from,
      'to': to,
      'max': mpMax,
      if (why.isNotEmpty) 'why': why,
      if (_vitals.restStartedAt != null) 'inn': true,
      'away': _vitals.expeditions.where((e) => !e.finished).length + _vitals.trips.length,
    };
    unawaited(() async {
      try {
        final old = await store.loadJson(_mpLogKey);
        final list = [...((old?['list'] as List?) ?? const []), entry];
        while (list.length > 40) {
          list.removeAt(0);
        }
        await store.saveJson(_mpLogKey, {'list': list});
      } catch (_) {}
    }());
  }

  static const _mpLogKey = 'mpLog';

  Future<void> _saveVitals() async {
    while (_vitalsSaving != null) {
      try {
        await _vitalsSaving;
      } catch (_) {}
    }
    _logMpChange();
    final f = store.saveVitals(_vitals);
    _vitalsSaving = f;
    try {
      await f;
    } finally {
      if (identical(_vitalsSaving, f)) _vitalsSaving = null;
    }
  }

  /// 레벨업 연출을 닫았을 때
  Future<void> acknowledgeLevelUp() async {
    final from = _profile.lastSeenLevel ?? player.level.level;
    await updateProfile(_profile.copyWith(lastSeenLevel: player.level.level));
    // Lv.20 보조 각인 2단계 (한 번 알림)
    if (from < JobPairRules.imprintDeepLevel &&
        player.level.level >= JobPairRules.imprintDeepLevel &&
        _jobs.awakened) {
      await _saveJobs(_jobs.copyWith(newJobs: [..._jobs.newJobs, 'deep']));
    }
    // 새 분신의 잿빛 틈이 열렸으면 첫 펫 한마디
    _checkAct2();
  }

  Future<void> _startPlaying() async {
    _starting = true;
    _startLoaded.clear();
    try {
      await _startPlayingInner();
    } finally {
      _starting = false;
    }
  }

  Future<void> _startPlayingInner() async {
    // 건강 데이터 권한·위치는 늦으면 기다리지 않는다 (화면 먼저, 뒤에서 채운다)
    final perm = health.requestPermission().catchError((_) => false);
    _healthGranted =
        await perm.timeout(const Duration(seconds: 8), onTimeout: () {
      // 늦게 허용되면 그때 걸음을 채운다
      unawaited(perm.then((granted) async {
        if (granted && !_healthGranted && _ready) {
          _healthGranted = true;
          try {
            await sync();
          } catch (_) {}
        }
      }));
      return false;
    });
    try {
      _vitals = await store.loadVitals();
      _mpLogged = _vitals.mp;
    } catch (_) {
      _loadIssues.add('vitals');
      _vitals = const Vitals();
    }
    _alloc = await _load(AppController._statsKey, StatAlloc.fromJson, const StatAlloc());
    _fetch = await _load(FetchOps._fetchKey, FetchTrip.listFromJson, const <FetchTrip>[]);
    _armory = await _load(AppController._armoryKey, Armory.fromJson, const Armory());
    final feel = await _load(AppController._feelKey, (j) => j, const <String, dynamic>{});
    _vibrate = feel['vibrate'] != false;
    _shake = feel['shake'] != false;
    _sound = feel['sound'] != false;
    // 배경음악 (처음 켬 · 60%) · 효과음 크기
    _bgm = feel['bgm'] != false;
    _bgmVol = ((feel['bgmVol'] as num?)?.toDouble() ?? Bgm.defaultVolume).clamp(0.0, 1.0).toDouble();
    _sfxVol = ((feel['sfxVol'] as num?)?.toDouble() ?? 1.0).clamp(0.0, 1.0).toDouble();
    _syncAudio();
    _fastBattle = feel['fast'] == true;
    _poisonTipSeen = feel['poisonTip'] == true;
    _petCodexSeen = feel['petCodex'] == true;
    _petCodexAnnounced = feel['petCodexNotice'] == true;
    _codexSeen = feel['codexSeen'] is List ? {for (final v in feel['codexSeen'] as List) '$v'} : null;
    _codexAnnounced =
        feel['codexNoticed'] is List ? {for (final v in feel['codexNoticed'] as List) '$v'} : null;
    _adPersonal = feel['adPersonal'] is bool ? feel['adPersonal'] as bool : null;
    _tutorial = await _load(
        AppController._tutorialKey, (j) => (j['step'] as num?)?.toInt() ?? 0, 0);
    // 연출 단계에서 앱을 껐다 켜면 첫 전투부터 이어서
    if (_tutorial == TutorialStep.intro.index && !_justAwakened) {
      _tutorial = TutorialStep.hunt.index;
      await _saveJson(AppController._tutorialKey, {'step': _tutorial});
    }
    _tiredUntil = await _load(AppController._tiredKey,
        (j) => DateTime.tryParse('${j['until'] ?? ''}'), null);
    _board = await _load(AppController._boardKey, BoardState.fromJson, const BoardState());
    _bag = await _load(AppController._bagKey, BagState.fromJson, const BagState());
    _pets = await _load(AppController._petsKey, PetState.fromJson, const PetState());
    _jobs = await _load(AppController._jobsKey, JobState.fromJson, const JobState());
    _alc = await _load(AppController._alchemyKey, AlchemyState.fromJson, const AlchemyState());
    _gather = await _load(AppController._gatherKey, GatherState.fromJson, const GatherState());
    _harvest =
        await _load(AppController._harvestKey, HarvestState.fromJson, const HarvestState());
    _drive = await _load(AppController._driveKey, DriveState.fromJson, const DriveState());
    // 오래전에 막힌 화면은 풀어 둔다 (위치가 꺼져 있으면 끝을 알 수 없다)
    if (_drive.mode != DriveMode.none &&
        (_drive.askedAt == null ||
            _clock().difference(_drive.askedAt!) > const Duration(minutes: 30))) {
      _drive = _drive.copyWith(mode: DriveMode.none);
    }
    _mail = await _load(AppController._mailKey, MailState.fromJson, const MailState());
    final gates = await _load(AppController._gatesKey, (j) => j, null);
    if (gates == null) {
      // 이번 묶음 전부터 하던 사람: 기능을 잠그지 않는다
      _legacyGates = true;
      _introsSeen = {for (final f in Feature.values) f.name};
      _hpTipShown = true;
      await _saveGates();
    } else {
      _legacyGates = gates['legacy'] != false;
      _introsSeen = {
        for (final x in (gates['seen'] as List?) ?? const []) '$x'
      };
      _hpTipShown = gates['hpTip'] == true || _legacyGates;
      _gates28 = gates['v28'] == true;
      _harvestAll = gates['harvestAll'] == true;
      _alchemyKept = gates['alchemyKept'] == true;
    }
    final prophecy = await _load(AppController._prophecyKey, (j) => j, null);
    _prophecy = ((prophecy?['got'] as num?) ?? 0).toInt().clamp(0, 3);
    // 한 번만 주는 선물은 안내 기록과 따로. 예전 기록은 받은 것으로 옮긴다
    final gifts = await _load(AppController._giftsKey, (j) => j, null);
    if (gifts == null) {
      _gifts = {
        if (_introsSeen.contains('freeWeapon')) Gift.firstWeapon,
        if (_harvest.granted) Gift.firstTools,
      };
      await _saveGifts();
    } else {
      _gifts = {for (final x in (gifts['got'] as List?) ?? const []) '$x'};
    }
    // 초반 내 둘레 몬스터의 그날 기준 자리
    final near = await _load(AppController._nearKey, (j) => j, null);
    if (near != null &&
        near['day'] is String &&
        near['lat'] is num &&
        near['lng'] is num) {
      _nearDay = near['day'] as String;
      _nearAnchor = GeoPoint(
          (near['lat'] as num).toDouble(), (near['lng'] as num).toDouble());
    }
    // 안내·튜토리얼 몬스터·꽃 자리 (그날 한 번 정하면 고정)
    final pins = await _load(AppController._pinsKey, (j) => j, null);
    if (pins != null && pins['day'] is String && pins['spots'] is Map) {
      _pinsDay = pins['day'] as String;
      _pins = {
        for (final e in (pins['spots'] as Map).entries)
          if (e.value is List && (e.value as List).length == 2)
            '${e.key}': GeoPoint(((e.value as List)[0] as num).toDouble(),
                ((e.value as List)[1] as num).toDouble()),
      };
    }
    await sync();
    // 레벨 곡선을 바꾸기 전 계정은 레벨 · 진행 비율을 지키고 한 번만 새 표로
    await _migrateLevel97();
    await _migrateLevel98();
    // 이미 넘은 레벨의 기능은 안내 없이 그대로 연다
    if (!_legacyGates && !_gates28) await _migrateGates28();
    // 숨은 숙련도 (없으면 지금까지 한 횟수로 시작 값을 채운다)
    await _loadMastery();
    // 스킬 두 갈래·스킬 페이지 (예전 기록 옮기기)
    await _migrateSkills31();
    await _migrateJobs57(); // 직업 개편
    await _cleanRemoved102(); // 지운 직업 · 물건 정리
    await _fitSkillPool(); // 한 주머니
    // 2막: 진행 (없으면 처음부터. Lv.12 이상 예전 계정은 분노의 잿빛 틈부터)
    _act2 = await _load(AppController._act2Key, Act2State.fromJson, const Act2State());
    // 마을 (없으면 처음부터: 소개·마을 사람 첫 한마디를 한 번씩)
    final village = await _load(AppController._villageKey, (j) => j, null);
    // 마을 사람 이름 바꿈(토비→미나 · 브론→도르군 · 엘라→엘리엘) — 만난 기록은 그대로 이어 감
    String renamed(String k) => VillageRules.renamed[k] ?? k;
    _village = {
      for (final x in (village?['seen'] as List?) ?? const [])
        '$x'.startsWith('met:') ? 'met:${renamed('$x'.substring(4))}' : '$x'
    };
    _npcVisits = {
      for (final e in ((village?['visits'] as Map?) ?? const {}).entries)
        if (e.value is num) renamed('${e.key}'): (e.value as num).toInt(),
    };
    // 읽기 전에 모아 둔 마을 표시를 합쳐 저장
    if (_villagePending.isNotEmpty) {
      final pend = [..._villagePending];
      _villagePending.clear();
      await _markVillage(pend);
    }
    await _markFirstWeaponGift(); // 예전 공짜 첫 무기에 「받은 선물」 표시 (82: 마을 기록을 읽은 뒤로)
    _act2Ready = true;
    // 이미 열린 건물은 완공 그림 그대로 (연출 없음)
    await _migrateBuilt44();
    await _migrateBuilt43();
    _checkAct2();
    // 마을 사람 친해지기 (없으면 지금까지 기록으로 시작 점수를 어림)
    await _loadNpc();
    // 훈련장 (하루 훈련 · 펫 훈련 · 시련)
    _training = await _load(AppController._trainingKey, TrainingState.fromJson, const TrainingState());
    // 약초밭 (예전 Lv.9 이상은 완공 그림 그대로)
    _garden = await _load(AppController._gardenKey, GardenState.fromJson, const GardenState());
    await _migrateBuilt48();
    // 하이랜드 (없으면 처음부터. 예전 Lv.17 이상은 첫 섬이 뜰 때 첫 장면 한 번)
    _highland = await _load(AppController._highlandKey, HighlandState.fromJson, const HighlandState());
    // 주점 (없으면 처음부터. 만남·거래소는 마을 기록 'meet'·'market')
    _tavern = await _load(AppController._tavernKey, TavernState.fromJson, const TavernState());
    // 3막 (없으면 처음부터, 3막이 열리기 전 걸음은 셈하지 않음)
    _act3 = await _load(AppController._act3Key, Act3State.fromJson, const Act3State());
    _act4 = await _load(AppController._act4Key, Act4State.fromJson, const Act4State());
    // 길의 단서로 (지금 계정 한 번 — 중간 보스를 쓰러뜨렸으면 ①, 걸음은 0부터)
    if (_act3.opened && !_act3.has('clue99')) {
      _clueStart();
      await _saveJson(AppController._act3Key, _act3.toJson());
    }
    // 이미 3막을 끝낸 계정은 4막이 열림 (4막 기록이 없어도 그대로)
    if (_act3.has('act3End') && !_act4.opened) {
      _act4 = _act4.copyWith(opened: true, chapter: 1, chapterSteps: _history.fold<int>(0, (t, r) => t + r.steps));
      await _saveJson(AppController._act4Key, _act4.toJson());
    }
    // 5막 (4막을 끝낸 계정은 열림, 기록이 없어도 그대로)
    _act5 = await _load(AppController._act5Key, Act5State.fromJson, const Act5State());
    if (_act4.done && !_act5.opened) {
      _act5 = _act5.copyWith(opened: true, chapter: 1, chapterSteps: _history.fold<int>(0, (t, r) => t + r.steps));
      await _saveJson(AppController._act5Key, _act5.toJson());
    }
    // 건물 레벨업 (없으면 모두 ★1)
    _buildings = await _load(AppController._buildingsKey, BuildingState.fromJson, const BuildingState());
    // 정기 공성전 일정 (서버가 알려 준 것)
    await _loadSiegeSchedule();
    // 에르바르드 연대기 · 운영자 스위치
    _chron = await _load(AppController._chronKey, ChronicleState.fromJson, const ChronicleState());
    await _loadChronOpen();
    _chronRoll();
    // 파티 (발자국 표 · 깃발 · 함께 잡은 몬스터)
    _partyLocal = await _load(AppController._partyKey, PartyLocal.fromJson, const PartyLocal());
    // 기운(속성 점수) — 처음이면 남은 기록으로 한 번 세고, 대사 없이
    final aura = await _load(AppController._auraKey, (j) => j, null);
    if (aura == null || aura['v32'] != true) {
      await _seedAura();
    } else {
      _auraAnnounced = aura['main'] as String?;
      _elementSeed = {
        for (final e in ((aura['seed'] as Map?) ?? const {}).entries)
          if (ElementRules.parse('${e.key}') case final el?)
            el: (e.value as num).toDouble(),
      };
    }
    // 가방 — 새로 얻은 것 · 최근 얻은 차례 · 정렬
    _bagView = await _loadRaw('bagView');
    // 정령 · 마을 사람 대사 차례 번호
    final turns = await _loadRaw('talkTurns');
    _talkTurns = {
      for (final e in (turns ?? const {}).entries)
        if (e.value is num) e.key: (e.value as num).toInt(),
    };
    final titles = await _loadRaw(AppController._titlesKey);
    _seenTitles = titles == null
        ? {...player.titles}
        : {
            for (final n in (titles['seen'] as List? ?? const []))
              if (TitleRules.parse(n as String) case final t?) t,
          };
    // 예전 기록은 지금 가진 칭호를 이미 보여 준 것으로 (빛나지 않게)
    final listed = titles?['listed'] as List?;
    _listedTitles = listed == null
        ? {...player.titles}
        : {
            for (final n in listed)
              if (TitleRules.parse(n as String) case final t?) t,
          };
    if (titles == null || listed == null) await _saveSeenTitles();
    if (_alloc.seenLife == null) {
      // 예전 저장본·처음 각성: 지금 생활 보너스까지는 이미 알려 준 것으로 친다
      _alloc = _alloc.copyWith(seenLife: StatRules.lifeBonus(_history));
      await _saveJson(AppController._statsKey, _alloc.toJson());
    }
    // 위치 권한은 오래 기다리지 않는다 (늦으면 화면 먼저, 뒤에서 마저 채운다)
    try {
      await _startExploring()
          .catchError((_) {})
          .timeout(const Duration(seconds: 6));
    } catch (_) {}
    // 예전 저장본처럼 확인한 레벨이 없으면 지금 레벨부터 센다 (연출 없이)
    if (_profile.lastSeenLevel == null) {
      _profile = _profile.copyWith(lastSeenLevel: player.level.level);
      await store.saveProfile(_profile);
    }
    // 지워진 마을 기록 되살리기 (한 번) · 지난 기능 안내는 봤음으로
    await _reviveVillage82();
    await _seenUsedFeatures82();
    _ready = true;
    // 켤 때 한 번 — 칸보다 많으면 최근 것부터 · 예전 창에 맡긴 것도 우편함으로
    await _serial(() async {});
    // 기록을 다 읽은 뒤 한 번 더 (걸음으로 쌓이는 것들 — 켜는 중에는 건너뜀)
    await refreshVitals();
    await checkLegalNotices();
    _notifyRaw();
  }

  Future<void> sync() async {
    final now = _clock();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    _history = await store.loadHistory();

    // 건강 앱은 잠금 밖에서 기다리고, 받은 걸음만 최신 기록에 합친다.
    // (기다리는 사이 원정 보상 등이 저장돼도 덮어쓰지 않게)
    final y = _find(yesterday);
    DailyRecord? yHealth;
    if (_healthGranted && y != null) {
      yHealth = await _withHealth(y, yesterday, today)
          .then<DailyRecord?>((r) => r)
          .catchError((_) => null)
          .timeout(const Duration(seconds: 8), onTimeout: () => null);
    }
    final base = _find(today) ?? DailyRecord(date: today, stepGoal: stepGoal);
    DailyRecord? tHealth;
    if (_healthGranted) {
      tHealth = await _withHealth(base, today, now)
          .then<DailyRecord?>((r) => r)
          .catchError((_) => null)
          .timeout(const Duration(seconds: 8), onTimeout: () => null);
    }

    await _serial(() async {
      _history = await store.loadHistory();
      final yNow = _find(yesterday);
      if (yNow != null && yHealth != null) {
        await store.upsert(_withQuests(_healthOnto(yNow, yHealth)));
      }
      final tNow =
          _find(today) ?? DailyRecord(date: today, stepGoal: stepGoal);
      final merged = tHealth == null ? tNow : _healthOnto(tNow, tHealth);
      await store.upsert(_withQuests(merged.copyWith(openedApp: true)));
      _history = await store.loadHistory();
      // 걷기·탐험 숙련도 (열쇠 게이지 보너스·단계 대사)
      await _checkWalkMastery();
      await refreshVitals();
    });
    // 처음 셀 때는 지금까지 발견한 것을 모두 본 것으로
    if (_codexSeen == null || _codexAnnounced == null) {
      _codexSeen ??= codexEntries.keys.toSet();
      _codexAnnounced ??= codexEntries.keys.toSet();
      await _saveFeel();
    }
    _notifyRaw();
  }

  /// 건강 앱에서 읽은 칸(걸음·밤 걸음·아침 걸음·걸음 물약 게이지)만 [latest] 에 합친다
  DailyRecord _healthOnto(DailyRecord latest, DailyRecord health) {
    var out = latest.copyWith(
        steps: health.steps,
        stepsAfter8pm: health.stepsAfter8pm,
        stepsMorning: health.stepsMorning,
        stepsNight: health.stepsNight,
        stepsDawn: health.stepsDawn);
    final bonus = health.counters['gaugeBonus'];
    if (bonus != null && bonus > (out.counters['gaugeBonus'] ?? 0)) {
      out = out.copyWith(counters: {...out.counters, 'gaugeBonus': bonus});
    }
    // 손으로 입력한 걸음 (건강 앱 값 그대로)
    final manual = health.counters[AppController.manualStepsKey];
    if (manual != null && manual != out.counters[AppController.manualStepsKey]) {
      out = out.copyWith(counters: {...out.counters, AppController.manualStepsKey: manual});
    }
    return out;
  }
}
