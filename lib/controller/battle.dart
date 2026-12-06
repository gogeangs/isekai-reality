part of '../app_controller.dart';

/// 던전·필드 전투·전투 설정·패배 (묶음 21: [AppController] 에서 나눔. 상태 칸은 본체에 있다)
extension BattleOps on AppController {

  // ───────────────────────────────────────────── 던전 · 필드 몬스터

  /// 지금 싸울 수 있는지. 차량 속도로 움직이는 중에는 전투하지 않는다.
  bool get canFightNow {
    final fix = _lastFix;
    return fix == null || ExplorationRules.countsAsExploring(fix);
  }

  /// 지금 미궁 입구 근처인지 (던전 보상 1.5배, 장소 전용 몬스터)
  bool get atGate {
    final fix = _lastFix;
    if (fix == null) return false;
    return ExplorationRules.placesInReach(area, fix.point)
        .any((p) => p.kind == PlaceKind.labyrinthGate);
  }

  /// 묶음 70 #296: 던전 하루 상한 없음 — 들어갈 때마다 경험치 · 보상
  bool get dungeonExpLeftToday => true;

  /// 던전을 연다. 열쇠가 없거나 이동 중이면 null.
  /// 열쇠는 전투가 끝날 때([finishDungeon]) 쓴다. 중간에 나가면 쓰지 않는다.
  /// HP가 0이면 싸울 수 없다 (여관에서 쉬거나 물약·걷기로 채운다).
  /// 여관에서 쉬는 중이었다면 싸우는 순간 휴식이 끝난다 (화면에서 먼저 묻는다).
  Battle? startDungeon() {
    final p = player;
    if (p.gauge.keysAvailable <= 0 || !canFightNow || hp <= 0) return null;
    _stopResting();
    // 묶음 49 #235: 엠버와 함께면 던전에서 한 번 되살아남
    // 묶음 97 #492: 던전은 속성 공격이 더 아픔 (2막부터 — 처음 던전은 그대로)
    return _withEdge(oreAct >= 2 ? AlchemyRules.edgeDungeon : 0, _withPhoenix(_withJob(Battle.forPlayer(
      level: p.level.level,
      stats: combatStats,
      floors: BattleRules.dungeonFloors(
          level: p.level.level, atGate: atGate, rng: _random, day: _clock()),
      rng: _random,
      startHp: hp,
      skillChargeTicks: _skillTicks(p),
      gear: gear,
      // 묶음 27 #176: 그 무기 전투 숙련도 (숨김)
      power: combatPower() * jobPower,
      petSkill: companionPet?.skill,
      petAdult: companionPet?.adult ?? false,
      petResonant: companionPet != null && petResonant(companionPet!),
      potions: battlePotions,
      autoHp: _alc.autoHp,
      autoCure: _alc.autoCure,
      resist: activeResists,
      skillElement: companionPet?.element,
      mainElement: mainElement,
      weaponPotion: weaponPotionElement,
      telegraphs: true,
      heroSkills: true,
    ))));
  }

  /// 묶음 97 #492: 몬스터 속성 공격 · 상태 이상이 더 아픈 싸움
  Battle _withEdge(double edge, Battle b) {
    b.elementEdge = edge;
    return b;
  }

  int _skillTicks(PlayerState p) {
    final ex = expedition;
    if (ex != null && !ex.finished) {
      return Battle.skillUnavailable; // 동료가 원정을 가 있다
    }
    return TownRules.potionActive(p.today)
        ? RuleConstants.potionSkillChargeTicks
        : RuleConstants.skillChargeTicks;
  }

  /// 전투가 끝났거나 중간에 나왔을 때 남은 HP를 저장한다
  Future<void> keepBattleHp(Battle battle) =>
      _serial(() async {
    await _consumeBattlePotions(battle);
    // 묶음 97 #488: 대지의 숨결 — 이긴 싸움이 끝나면 HP 조금
    var hp = battle.playerHp;
    final eb = commonLevel(JobSkill.bookEarthBreath);
    if (eb > 0 && hp > 0 && battle.phase == BattlePhase.cleared) {
      hp = math.min(maxHp, hp + math.max(1, (maxHp * JobRules.earthBreathHeal(eb)).round()));
    }
    _vitals = _vitals.copyWith(hp: hp, lastMaxHp: maxHp);
    await _saveVitals();
    _notify();
  });

  /// 던전이 끝났을 때 결과를 기록한다. 받은 경험치를 돌려준다.
  Future<int> finishDungeon(Battle battle, {required bool atGate}) =>
      _serial(() async {
    if (!battle.isOver) return 0;
    await keepBattleHp(battle);
    await _wear(EquipmentRules.dungeonWear);
    await _spendBattleBuffs();
    final today = await _todayRecord();
    final run = DungeonRun(
        cleared: battle.phase == BattlePhase.cleared, atGate: atGate);
    var exp = ExpRules.dungeonRunExp(run);
    var mana = run.cleared
        ? RuleConstants.crystalsPerDungeonClear
        : RuleConstants.crystalsPerDungeonFail;
    // 지친 상태 (11-11 #75): 경험치·마석 -20% (숨김)
    final tiredExp = tired ? exp - _tiredCut(exp) : 0;
    final tiredMana = tired ? mana - _tiredCut(mana) : 0;
    exp -= tiredExp;
    mana -= tiredMana;
    // 묶음 99 #513: 장비 「경험치」 (기록 밖 몫으로 더함)
    final gearExp = (exp * gear.exOf(ExtraRules.exp)).round();
    exp += gearExp;
    _battleEgg = null; // 묶음 75 #327: 이번 전투에서 얻은 알만
    if (run.cleared && _pets.farewellDone) {
      await _maybeEgg(PetRules.dungeonEggChance, 'dungeon');
    }
    if (run.cleared) await _maybeNote(AlchemyRules.noteFromDungeon);
    final loot = LootRules.dungeon(
        cleared: run.cleared, rng: _random, boss: battle.floors.last.monster);
    // 던전 전용 재료 (11-11 #59)
    GatherRules.dungeon(run.cleared, _random)
        .forEach((k, v) => loot[k] = (loot[k] ?? 0) + v);
    // 묶음 31: 모험가 → 던전 클리어 보상이 늘어남 (숨김)
    final adv = JobRules.adventurerDungeon * jobTrait(JobId.adventurer);
    if (run.cleared && adv > 0) {
      for (final k in [...loot.keys]) {
        final x = loot[k]! * (1 + adv);
        loot[k] = x.floor() + (_random.nextDouble() < x - x.floor() ? 1 : 0);
      }
    }
    // 묶음 57: 훔치기 · 자물쇠 따기 → 하나 더 (숨김)
    if (run.cleared && loot.isNotEmpty) {
      var more = battle.extraLoot ? 1 : 0;
      if (await _consumeSkill(JobSkill.lockpick)) more++;
      for (var i = 0; i < more; i++) {
        final k = loot.keys.elementAt(_random.nextInt(loot.length));
        loot[k] = loot[k]! + 1;
      }
    }
    // 묶음 92 #459: 2막 이후 던전 보스 → 가끔 진화의 돌 (하루 1개까지)
    var evoDungeon = false;
    if (run.cleared &&
        _act2Ready &&
        (today.counters[PetEvoRules.dungeonKey] ?? 0) < PetEvoRules.dungeonPerDay &&
        _random.nextDouble() < PetEvoRules.dungeonChance) {
      loot[MaterialId.evoStone] = (loot[MaterialId.evoStone] ?? 0) + 1;
      evoDungeon = true;
    }
    // 묶음 93 #466: 2막 이후 던전 보스 → 25% 보석 1개 (보스 속성, 없으면 무작위)
    if (run.cleared && _act2Ready && _random.nextDouble() < PetEvoRules.dungeonGemChance) {
      final el = Monsters.info(battle.floors.last.monster).element ??
          Element.values[_random.nextInt(Element.values.length)];
      final g = Materials.elementGem(el);
      loot[g] = (loot[g] ?? 0) + 1;
    }
    // 묶음 97 #488: 던전 상자(끝까지) — 낡은 책장 1~2 · 보스 → 유성 베기 조각
    if (run.cleared) {
      _addDrop(loot, MaterialId.oldPage, BookDropRules.dungeonPage, 1 + _random.nextInt(2));
      _bossBookDrops(loot);
    }
    // 묶음 95 #479: 보스까지 끝낸 판은 우편함 그대로, 도중에 끝난 판(보통 층만)은 결과 창 팔기 / 버리기
    final mats = run.cleared ? await _fitBag(loot) : await _battleLoot(() => _fitBag(loot));
    await _save(today.copyWith(
      dungeonRuns: [...today.dungeonRuns, run],
      purifiedMonsterIds: _addMonsters(today, battle.purified),
      huntCounts: _addCounts(today, battle.purified),
      gains: DailyRecord.addCounts(today.gains, {
        ...HuntReward.ledger(materials: mats),
        if (gearExp > 0) 'exp': gearExp,
      }),
      counters: DailyRecord.addCounts(today.counters, {
        if (FieldMonsterRules.isNight(_clock()))
          'nightHunts': battle.purified.length,
        ..._elementCounters(battle.purified),
        if (tiredExp > 0) TownRules.tiredExpKey: tiredExp,
        if (tiredMana > 0) TownRules.tiredManaKey: tiredMana,
        if (evoDungeon) PetEvoRules.dungeonKey: 1,
      }),
    ));
    if (!run.cleared) await _defeated();
    if (companionPet != null && battle.purified.isNotEmpty) {
      await _givePetExp(
          companionPet!.uid, PetRules.expPerHunt * battle.purified.length);
    }
    _lastReward = HuntReward(
      exp: exp,
      manaStones: mana,
      gold: 0,
      materials: mats,
    );
    // 묶음 27 #176: 던전 클리어는 전투 숙련도 크게 (그때 든 무기도)
    if (run.cleared) {
      final w = _weaponKind;
      await gainMastery(Mastery.combat, MasteryRules.dungeonClear,
          details: [if (w != null) MasteryRules.weaponKey(w)]);
      await _npcTally(NpcTally.dungeon); // 묶음 42: 도르군·하르트 부탁
    }
    return exp;
  });

  /// 방금 끝난 사냥·던전의 보상 (결과 화면에 보여 준다)
  HuntReward get lastReward => _lastReward;

  /// 초반 내 둘레 몬스터를 보여 줄 때인지 (Lv.2~5, 튜토리얼 밖)
  bool get _nearOn {
    final lv = player.level.level;
    return !inTutorial && lv >= 2 && lv <= 5;
  }

  /// 묶음 25 #171: 나에게만 보이는 초반 몬스터 하루 3마리
  List<FieldSpawn> _nearSpawns() {
    final day = DailyRecord.dayKeyOf(_clock());
    if (!_nearOn) return const [];
    if (_nearDay != day) {
      // 아직 오늘 기준 자리가 없으면 지금 자리로 (튜토리얼이 막 끝났을 때 등)
      final here = _lastFix?.point;
      if (here == null) return const [];
      unawaited(_anchorNear(here));
    }
    final anchor = _nearAnchor;
    if (anchor == null || _nearDay != day) return const [];
    return FieldMonsterRules.nearSpawns(area,
        dayKey: day,
        anchor: anchor,
        roads: roads,
        exclusions: exclusions,
        level: player.level.level,
        luckBonus: modLuckBonus,
        night: FieldMonsterRules.isNight(_clock()),
        favored: ElementRules.challengers(mainElement),
        land: lands?.kindAt,
        tierLevel: spawnTierLevel);
  }

  /// 직업이 부르는 몬스터: 달빛 걸음(밤 몬스터) · 잿빛 추적(잿빛 몬스터) · 추적(고른
  /// 몬스터 하나) · 사냥꾼 사냥감 냄새(그날 기준 자리 둘레에 더)
  List<FieldSpawn> _moonSpawns() {
    final out = <FieldSpawn>[];
    final m = _jobs.marks;
    GeoPoint? at(String name, [String? old]) {
      final lat = m['${name}Lat'] ?? (old == null ? null : m['${old}Lat']);
      final lng = m['${name}Lng'] ?? (old == null ? null : m['${old}Lng']);
      return lat == null || lng == null ? null : GeoPoint(lat / 1e6, lng / 1e6);
    }

    List<FieldSpawn> around(GeoPoint p, String key, int count, {bool night = false}) =>
        FieldMonsterRules.nearSpawns(area,
            dayKey: key,
            anchor: p,
            count: count,
            roads: roads,
            exclusions: exclusions,
            level: player.level.level,
            luckBonus: modLuckBonus,
            night: night || FieldMonsterRules.isNight(_clock()),
            favored: ElementRules.challengers(mainElement),
            land: lands?.kindAt,
            tierLevel: spawnTierLevel);

    final moonUntil = _jobs.timed[JobSkill.moonWalk.name];
    final moonAt = at(JobSkill.moonWalk.name, 'moon');
    if (skillTimedOn(JobSkill.moonWalk) && moonAt != null && moonUntil != null) {
      out.addAll(around(moonAt, 'moon${moonUntil.millisecondsSinceEpoch}', 4,
          night: true));
    }
    final ashUntil = _jobs.timed[JobSkill.ashTrack.name];
    final ashAt = at(JobSkill.ashTrack.name);
    if (skillTimedOn(JobSkill.ashTrack) && ashAt != null && ashUntil != null) {
      for (final f in around(ashAt, 'ash${ashUntil.millisecondsSinceEpoch}', 3)) {
        out.add(FieldSpawn(
            id: f.id,
            monster: MonsterId.ashSlime,
            point: f.point,
            modifiers: f.modifiers));
      }
    }
    final trackUntil = _jobs.timed[JobSkill.track.name];
    final trackAt = at('track');
    final tm = m['trackMonster'];
    if (skillTimedOn(JobSkill.track) &&
        trackAt != null &&
        trackUntil != null &&
        tm != null &&
        tm >= 0 &&
        tm < MonsterId.values.length) {
      final id = 'track-${trackUntil.millisecondsSinceEpoch}';
      final mon = MonsterId.values[tm];
      out.add(FieldSpawn(
          id: id,
          monster: mon,
          point: trackAt,
          modifiers: ModifierRules.roll(id, mon, player.level.level,
              bonus: modLuckBonus)));
    }
    // 묶음 31: 사냥꾼 → 주변에 사냥감이 더 (그날 기준 자리 둘레)
    final hunt = (4 * JobRules.hunterSpawns * jobTrait(JobId.hunter)).round();
    final day = DailyRecord.dayKeyOf(_clock());
    final anchor = _nearAnchor;
    if (hunt > 0 && anchor != null && _nearDay == day) {
      out.addAll(around(anchor, '$day-hunt', hunt));
    }
    // 묶음 49 #235: 녹턴(밤 몬스터) · 엠버(잿빛 몬스터)
    out.addAll(_heroSpawns(around));
    return out;
  }

  /// 그날 처음 위치를 잡은 곳을 기준 자리로 (하루 동안 고정)
  Future<void> _anchorNear(GeoPoint p) async {
    if (!_nearOn) return;
    final day = DailyRecord.dayKeyOf(_clock());
    if (_nearDay == day) return;
    _nearDay = day;
    _nearAnchor = p;
    await _saveJson(AppController._nearKey,
        {'day': day, 'lat': p.lat, 'lng': p.lng});
  }

  /// 묶음 66 #267: 몬스터 칸(4시간)이 바뀌면 지도를 다시 그림
  void spawnSlotChanged() => _notify();

  /// 지금 몬스터 칸 키 (바뀌었는지 보려고)
  String get spawnSlot => FieldMonsterRules.slotKey(_clock());

  /// 「몬스터가 바뀌기까지 ○시간 ○분」
  String get spawnSlotText => FieldMonsterRules.untilText(_clock());

  /// 오늘 아직 사냥하지 않은 필드 몬스터 (11-11 #69: 5마리 뒤에도 계속 나온다)
  List<FieldSpawn> get todaySpawns {
    final today = player.today;
    final done = {...?today?.purifiedSpawnIds, ...?today?.fledSpawnIds};
    for (final away in activeExpeditions) {
      done.add(away.spawnId);
    }
    // 묶음 18 #150: 튜토리얼 중에는 튜토리얼 몬스터만
    if (inTutorial) {
      return _tutorialSpawns(
              _lastFix?.point ?? fallbackCenter ?? area.bounds.center)
          .where((s) => !done.contains(s.id))
          .toList();
    }
    final center = _lastFix?.point ?? fallbackCenter;
    if (center == null) return const [];
    return _withFarSight(FieldMonsterRules.spawnsFor(area, _clock(),
            center: center,
            roads: roads,
            exclusions: exclusions,
            level: player.level.level,
            luckBonus: modLuckBonus,
            favored: ElementRules.challengers(mainElement),
            land: lands?.kindAt,
            lampMonsters: lampMonsters,
            lampShare: BaldrinRules.realMapShare,
            tierLevel: spawnTierLevel)
        .followedBy(calledSpawns) // 부르는 물약 (11-11 #57)
        .followedBy(_tutorialSpawns(center))
        .followedBy([if (guideSpawn != null) guideSpawn!])
        .followedBy(_nearSpawns())
        .followedBy(_moonSpawns())
        .where((s) => !done.contains(s.id))
        .toList());
  }

  /// 도감 펫 탭이 열렸는지 (묶음 15 #116): 정령과 이별한 뒤(알 부화가 가능해진 뒤)에만.
  /// 그 전에는 알이 있어도 숨긴다 (펫이 드러나지 않게)
  bool get petCodexOpen => _pets.farewellDone;

  /// 펫 탭에 새 표시 (아직 열어 보지 않았으면)
  bool get petCodexNew => petCodexOpen && !_petCodexSeen;

  /// 「새 도감이 열렸어요」를 아직 알리지 않았으면 true
  bool get petCodexToAnnounce => petCodexOpen && !_petCodexAnnounced;

  Future<void> markPetCodexSeen() async {
    if (_petCodexSeen) return;
    _petCodexSeen = true;
    await _saveFeel();
  }

  /// 묶음 70 #293: 도감에 오른 칸 ('m:<몬스터>' / 'p:<펫>') → 보이는 이름
  Map<String, String> get codexEntries => {
        for (final m in purifiedEver)
          if (Monsters.codexGroup(m) != null) 'm:${m.name}': Monsters.info(m).name,
        if (petCodexOpen)
          for (final p in _pets.seen) 'p:${p.name}': PetRules.info(p).name,
      };

  /// 도감을 연 뒤로 새로 오른 칸 (반짝임 + 점)
  Set<String> get codexFresh {
    final seen = _codexSeen;
    if (seen == null) return const {};
    return {for (final k in codexEntries.keys) if (!seen.contains(k)) k};
  }

  /// 묶음 85 #419: 프로필 얼굴 · 도감 버튼 빨간 점
  bool get codexHasNew => codexFresh.isNotEmpty || petCodexNew;

  /// 아직 위쪽 띠로 알리지 않은 새 칸의 이름 (처음 발견)
  List<String> get codexToAnnounce {
    final done = _codexAnnounced;
    if (done == null) return const [];
    return [
      for (final e in codexEntries.entries)
        if (!done.contains(e.key)) e.value
    ];
  }

  Future<void> markCodexAnnounced() async {
    if (_codexAnnounced == null) return;
    _codexAnnounced = {..._codexAnnounced!, ...codexEntries.keys};
    await _saveFeel();
  }

  Future<void> markCodexSeen() async {
    if (_codexSeen == null) return;
    final all = codexEntries.keys.toSet();
    if (_codexSeen!.containsAll(all)) return;
    _codexSeen = {..._codexSeen!, ...all};
    await _saveFeel();
  }

  Future<void> markPetCodexAnnounced() async {
    if (_petCodexAnnounced) return;
    _petCodexAnnounced = true;
    await _saveFeel();
  }

  bool get vibrate => _vibrate;
  bool get screenShake => _shake;
  bool get sound => _sound;
  bool get fastBattle => _fastBattle;

  /// 처음 중독됐을 때 해독제 안내를 이미 보여 줬는지
  bool get poisonTipSeen => _poisonTipSeen;

  Future<void> _saveFeel() async {
    await _saveJson(AppController._feelKey, {
      'vibrate': _vibrate,
      'shake': _shake,
      'sound': _sound,
      'bgm': _bgm,
      'bgmVol': _bgmVol,
      'sfxVol': _sfxVol,
      'fast': _fastBattle,
      'poisonTip': _poisonTipSeen,
      'petCodex': _petCodexSeen,
      'petCodexNotice': _petCodexAnnounced,
      if (_codexSeen != null) 'codexSeen': [..._codexSeen!],
      if (_codexAnnounced != null) 'codexNoticed': [..._codexAnnounced!],
      'adPersonal': _adPersonal,
    });
    _notify();
  }
  bool? get adPersonal => _adPersonal;

  Future<void> setAdPersonal(bool on) async {
    _adPersonal = on;
    await _saveFeel();
    _notify();
  }

  Future<void> setVibrate(bool on) async {
    _vibrate = on;
    await _saveFeel();
  }

  Future<void> setScreenShake(bool on) async {
    _shake = on;
    await _saveFeel();
  }

  Future<void> setSound(bool on) async {
    _sound = on;
    _syncAudio();
    await _saveFeel();
  }

  // ───────────── 묶음 102 #532 배경음악 · 효과음 크기

  bool get bgmOn => _bgm;
  double get bgmVolume => _bgmVol;
  double get sfxVolume => _sfxVol;

  Future<void> setBgm(bool on) async {
    _bgm = on;
    _syncAudio();
    await _saveFeel();
  }

  /// 크기 (0~1). 끌면서 자주 부르므로 저장은 [save] 일 때만
  Future<void> setBgmVolume(double v, {bool save = true}) async {
    _bgmVol = v.clamp(0.0, 1.0).toDouble();
    _syncAudio();
    if (save) {
      await _saveFeel();
    } else {
      _notify();
    }
  }

  Future<void> setSfxVolume(double v, {bool save = true}) async {
    _sfxVol = v.clamp(0.0, 1.0).toDouble();
    _syncAudio();
    if (save) {
      await _saveFeel();
    } else {
      _notify();
    }
  }

  /// 설정을 소리 쪽에 알림 (앱 전체에 하나)
  void _syncAudio() {
    Sfx.enabled = _sound;
    Sfx.master = _sfxVol;
    Bgm.instance.configure(enabled: _bgm, volume: _bgmVol);
  }

  Future<void> setFastBattle(bool on) async {
    _fastBattle = on;
    await _saveFeel();
  }

  Future<void> markPoisonTipSeen() async {
    if (_poisonTipSeen) return;
    _poisonTipSeen = true;
    await _saveFeel();
  }

  /// 지친 상태인지 (패배 뒤 1시간, 여관에 들르면 풀림). 경험치·마석이 줄어드는 정도는 숨김.
  bool get tired => _tiredUntil != null && _clock().isBefore(_tiredUntil!);

  /// 지친 상태가 풀리는 때
  DateTime? get tiredUntil => tired ? _tiredUntil : null;

  int _tiredCut(int v) => (v * RuleConstants.tiredRewardMultiplier).round();

  Future<void> _setTired(DateTime? until) async {
    _tiredUntil = until;
    await _saveJson(
        AppController._tiredKey, {if (until != null) 'until': until.toIso8601String()});
  }

  /// 졌을 때: 입은 장비 내구도가 더 깎이고, 1시간 지친다 (겹치지 않고 시간만 다시).
  /// 금화·아이템은 잃지 않는다.
  Future<void> _defeated() async {
    await _wear(RuleConstants.defeatExtraWear);
    await _setTired(_clock().add(RuleConstants.tiredFor));
  }

  void _stopResting() {
    if (_vitals.restStartedAt != null) {
      // 그때까지 찬 만큼은 그대로 가지고 간다 (묶음 15 #107 · 81 #373)
      final (v, job) = _innGain(_vitals, _clock(), hp);
      if (job != null) unawaited(_setJobMp(job));
      _vitals = v.copyWith(clearRest: true);
      unawaited(_saveVitals());
      unawaited(notifier?.cancel(NotifyId.rest));
      _innNotifyAt = null;
    }
  }

}
