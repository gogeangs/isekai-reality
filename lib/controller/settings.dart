part of '../app_controller.dart';

/// 설정·불씨 색 (묶음 21: [AppController] 에서 나눔. 상태 칸은 본체에 있다)
extension SettingsOps on AppController {

  // ───────────────────────────────────────────── 불씨 색 (11-11 묶음 13: 날씨 기능은 뺐다. 기기 시간만)

  /// 불씨 빛 색 (낮 황금, 밤 보라)
  BulssiMood get bulssiMood => BulssiMoods.of(now: _clock());
  int get renameCost => _profile.renames == 0 ? 0 : AppController.renameGold;

  /// 이미 쓰는 이름인지 (11-11 #72): 마을 사람·정령·펫 이름과 겹치면 안 된다.
  /// (다른 모험가와의 중복 확인은 서버가 생기면 #49에서 더한다)
  bool nameTaken(String name) {
    final n = name.trim();
    if (n.isEmpty) return false;
    return {
      MailRules.hart,
      MailRules.mina,
      MailRules.dorgun,
      MailRules.eliel,
      // 묶음 35: 마을 사람 7명
      for (final n in VillageRules.npcs) n.name,
      _profile.spiritName,
      for (final p in _pets.pets) p.name,
    }.contains(n);
  }

  /// 내 이름을 바꾼다. 빈 이름·같은 이름이면 그대로, 금화가 모자라면 false.
  Future<bool> renameHero(String name) =>
      _serial(() async {
    final n = name.trim();
    if (n.isEmpty || n == _profile.name || nameTaken(n) || NameRules.banned(n)) return false;
    final cost = renameCost;
    if (player.gold < cost) return false;
    if (cost > 0) {
      final today = await _todayRecord();
      await _save(today.copyWith(
          spends: DailyRecord.addCounts(today.spends, {Wallet.gold: cost})));
    }
    await updateProfile(
        _profile.copyWith(name: n, renames: _profile.renames + 1));
    return true;
  });

  // 정령 이름·종류는 각성 때 정하면 바꿀 수 없다 (11-11 #53)

  /// 테스트 결과 모으기용 하루별 기록 (CSV). 위치 좌표·이름은 넣지 않는다.
  String exportRecordsCsv() {
    final p = player;
    final b = StringBuffer(
        '날짜,걸음,목표,던전,던전클리어,필드몬스터,새장소,다시방문,새안개,휴식,경험치,레벨\n');
    var total = 0;
    for (var i = 0; i < _history.length; i++) {
      final r = _history[i];
      total += p.dailyExp[i].total;
      b.writeln([
        r.dayKey,
        r.steps,
        r.stepGoal,
        r.dungeonRuns.length,
        r.dungeonRuns.where((x) => x.cleared).length,
        r.fieldMonstersPurified,
        r.newPlacesVisited,
        r.placesRevisited,
        r.newCellsRevealed,
        r.restsCompleted,
        p.dailyExp[i].total,
        LevelRules.fromTotalExp(total).level,
      ].join(','));
    }
    b.writeln('# 칭호 ${p.titles.length}개, '
        '도감 ${purifiedEver.length}종');
    return b.toString();
  }

  /// 묶음 97 #486: 레벨 곡선을 바꾸기 전 계정 — 켤 때 한 번만, 예전 표의 레벨 · 그 레벨 안 진행 비율을 지키도록
  /// 새 표와의 차이를 오늘 기록에 더해 둔다 (배율 없이). 레벨 · 스킬 포인트 · 3막 진행은 그대로
  Future<void> _migrateLevel97() => _migrateCurve(AppController._level97Key, 97, LevelRules.fixKey);

  /// 묶음 98 #502: 0.04 표 → 0.06 표 (켤 때 한 번, 'level97'과 따로)
  Future<void> _migrateLevel98() => _migrateCurve(AppController._level98Key, 98, LevelRules.fixKey98);

  /// 레벨 표를 [curve] 차례로 옮김 — 앞 표의 레벨 · 진행 비율 그대로 (그날 기록 [key]에 더함)
  Future<void> _migrateCurve(String mark, int curve, String key) async {
    final done = await _load(mark, (j) => j, null);
    if (done != null) return;
    if (_history.isNotEmpty && !inTutorial) {
      final old = PlayerState.fromHistory(name: _profile.name, history: _history, curve: curve - 1).level;
      if (old.level > LevelRules.steepFrom) {
        final now = PlayerState.fromHistory(name: _profile.name, history: _history, curve: curve).totalExp;
        final delta = LevelRules.carryOver(old, curve: curve) - now;
        if (delta != 0) {
          final today = await _todayRecord();
          await _save(today.copyWith(counters: DailyRecord.addCounts(today.counters, {key: delta})));
        }
      }
    }
    await _saveJson(mark, {'v': curve});
  }

  /// 데이터 동의 철회: 기기에 저장한 모든 기록을 지우고 처음(각성)으로 돌아간다.
  /// 건강 앱·위치 권한 자체는 휴대폰 설정에서 끈다.
  Future<void> resetAll() async {
    await _locationSub?.cancel();
    _locationSub = null;
    await store.clearAll();
    _history = [];
    _lastFix = null;
    _lastDiscovery = null;
    _vitals = const Vitals();
    _board = const BoardState();
    _armory = const Armory();
    _alloc = const StatAlloc();
    _jobs = const JobState();
    _elementSeed = const {};
    _auraAnnounced = null;
    _profile = const PlayerProfile(name: '각성자');
    _needsAwakening = true;
    _ageBlocked = false;
    _notify();
  }

  Future<void> updateProfile(PlayerProfile profile) async {
    _profile = profile;
    await store.saveProfile(profile);
    _notify();
  }
}
