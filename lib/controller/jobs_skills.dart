part of '../app_controller.dart';

extension JobSkillOps on AppController {
  /// 배운 단계 (0 = 아직). 얻은 직업의 ① 공격 스킬은 적어도 Lv.1 · 산 스킬북도 적어도 Lv.1
  int skillLevel(JobSkill s) {
    final lv = _jobs.levelOf(s.name);
    if (lv > 0) return lv;
    if (JobRules.isCommon(s)) return _jobs.books.contains(s.name) ? 1 : 0;
    if (activePair?.skill == s) return 1; // 묶음 57: 특별 짝 스킬 (포인트 밖)
    final j = JobRules.jobOf(s);
    return _jobs.awakened &&
            _jobs.ownedJobs.contains(j) &&
            JobRules.info(j).skills.isNotEmpty &&
            JobRules.firstOf(j) == s
        ? 1
        : 0;
  }

  /// 묶음 86 #431: 한 주머니 — Lv.15부터 레벨마다 2점(묶음 93 #464). 주 · 보조 · 직업 숙련 · 공용 스킬에 나눠 씀
  int get skillPointsTotal =>
      _jobs.awakened ? JobRules.pointsFor(player.level.level) : 0;

  /// 배운 단계 중 포인트로 올린 몫 (각 직업 ① · 받은 스킬 · 산 스킬북의 첫 단계는 빼고)
  int _paidOf(String k, int lv) {
    final s = JobRules.parseSkill(k);
    if (s == null || lv <= 0) return 0;
    final freeFirst = _jobs.free.contains(k) ||
        (JobRules.isCommon(s) ? _jobs.books.contains(k) : JobRules.firstOf(JobRules.jobOf(s)) == s);
    // 묶음 98 #501: 희귀 스킬북으로 올린 단계는 포인트 밖
    final free = _jobs.marks[JobRules.bookFreeKey(k)] ?? 0;
    return math.max(0, JobRules.paidFor(lv, freeFirst: freeFirst) - free);
  }

  /// [job] 에 쓴 포인트 (스킬 + 직업 숙련)
  int skillPointsSpentOn(JobId job) {
    var n = 0;
    _jobs.learned.forEach((k, lv) {
      final s = JobRules.parseSkill(k);
      if (s == null || JobRules.isCommon(s) || JobRules.jobOf(s) != job) return;
      n += _paidOf(k, lv);
    });
    return n + _jobs.drillOf(job);
  }


  /// 주머니에서 쓴 포인트 모두
  int get skillPointsSpentAll {
    var n = 0;
    _jobs.learned.forEach((k, lv) => n += _paidOf(k, lv));
    _jobs.drill.forEach((_, v) => n += v);
    return n;
  }

  /// 남은 포인트 (한 주머니)
  int get skillPointsLeft => math.max(0, skillPointsTotal - skillPointsSpentAll);

  /// 예전 이름 — 이제 직업과 상관없이 같은 주머니
  int skillPointsLeftOn(JobId job) => skillPointsLeft;

  /// 배우거나(0 → 1) 한 단계 올릴 수 있는지 (트리 없이 원하는 순서대로)
  bool canRaiseSkill(JobSkill s) {
    if (!_jobs.awakened) return false;
    if (JobRules.isCommon(s)) {
      if (!_jobs.books.contains(s.name)) return false;
    } else {
      final job = JobRules.jobOf(s);
      if (!_jobs.ownedJobs.contains(job)) return false;
      if (job != mainJob && !subJobs.contains(job)) return false;
    }
    final lv = skillLevel(s);
    return lv < JobRules.maxSkillLevel &&
        JobRules.levelOpen(lv + 1, player.level.level) &&
        skillPointsLeft >= JobRules.stepCost(lv + 1);
  }

  /// 묶음 93 #464: 다음 단계가 포인트 2인데 1만 남았는지 (버튼 「포인트 2 필요」)
  bool skillNeedsMorePoints(JobSkill s) {
    final lv = skillLevel(s);
    return lv < JobRules.maxSkillLevel &&
        JobRules.levelOpen(lv + 1, player.level.level) &&
        skillPointsLeft > 0 &&
        skillPointsLeft < JobRules.stepCost(lv + 1);
  }

  /// 묶음 85 #414: 다음 단계가 레벨로 잠겨 있으면 열리는 레벨 (아니면 null)
  int? skillLockedAt(JobSkill s) {
    final lv = skillLevel(s);
    if (lv >= JobRules.maxSkillLevel) return null;
    return JobRules.levelOpen(lv + 1, player.level.level) ? null : JobRules.levelOpensAt(lv + 1);
  }

  /// 묶음 85 #414: 직업 숙련 (넣은 포인트 · 스킬 세기 배율)
  int jobDrill(JobId j) => _jobs.drillOf(j);
  double jobDrillPower(JobId j) => 1 + JobRules.drillPer * jobDrill(j);

  /// 묶음 86 #423: 그 직업 스킬을 내 레벨에서 열린 가장 높은 단계까지 모두 올렸는지 (직업 숙련이 열림)
  bool jobSkillsMaxed(JobId j) {
    final skills = JobRules.info(j).skills;
    final top = JobRules.openMaxLevel(player.level.level);
    return skills.isNotEmpty && skills.every((s) => skillLevel(s) >= top);
  }

  bool canRaiseDrill(JobId j) =>
      _jobs.awakened &&
      _jobs.ownedJobs.contains(j) &&
      j == mainJob && // 묶음 86 #433: 직업 숙련은 주 직업 칸에만
      jobSkillsMaxed(j) &&
      jobDrill(j) < JobRules.drillMax &&
      skillPointsLeft > 0;

  Future<bool> raiseDrill(JobId j) async {
    if (!canRaiseDrill(j)) return false;
    await _saveJobs(_jobs.copyWith(drill: {..._jobs.drill, j.name: jobDrill(j) + 1}));
    return true;
  }

  /// 묶음 86 #423: 새 단계가 열렸는데 직업 숙련에 점수가 있으면 한 줄 (Lv.25 · 35). 알림 뒤 null
  String? takeDrillNotice() {
    final lv = player.level.level;
    final top = JobRules.openMaxLevel(lv);
    if (top <= 3 || _jobs.drill.values.every((v) => v <= 0)) return null;
    final key = 'drillOpen$top';
    if ((_jobs.marks[key] ?? 0) > 0) return null;
    _jobs = _jobs.copyWith(marks: {..._jobs.marks, key: 1});
    unawaited(_saveJobs(_jobs));
    return '$top단계가 열렸어요 · 다시 나누기로 옮길 수 있어요';
  }

  /// 묶음 85 #414: 빨간 점 — 스킬을 아직 올릴 수 있을 때만 (직업 숙련 줄은 점을 띄우지 않음)
  bool skillRaisableOn(JobId j) =>
      _jobs.awakened && JobRules.info(j).skills.any(canRaiseSkill);

  /// 묶음 86 #431: 주머니에 남은 포인트가 있고 올릴 곳(직업 · 공용 스킬)이 있을 때
  bool get skillRaisable =>
      [if (mainJob != null) mainJob!, ...subJobs].any(skillRaisableOn) || commonSkills.any(canRaiseSkill);

  /// 포인트 1점으로 배우기·강화
  Future<bool> raiseSkill(JobSkill s) async {
    if (!canRaiseSkill(s)) return false;
    final was = skillLevel(s);
    await _saveJobs(_jobs.copyWith(
        learned: {..._jobs.learned, s.name: was + 1}));
    if (was == 0 && JobRules.skill(s).isBattle) await _fillLoadout('job:${s.name}');
    await _npcUse(Npc.sera);
    return true;
  }

  /// 처음 상태 (각 직업 ① · 받은 스킬 · 산 스킬북 Lv.1)
  Map<String, int> get _baseLearned => {
        for (final j in _jobs.ownedJobs)
          if (JobRules.info(j).skills.isNotEmpty) JobRules.firstOf(j).name: 1,
        for (final f in _jobs.free) f: 1,
        for (final b in _jobs.books) b: 1 + (_jobs.marks[JobRules.bookLvKey(b)] ?? 0),
      };

  /// 다시 나누기 (언제든 무료): 모든 직업 · 직업 숙련 · 공용 스킬에 쓴 포인트를 한꺼번에 돌려받는다
  Future<void> resetSkills() async {
    final keep = _baseLearned;
    final pending = [
      for (final p in _jobs.pending)
        if (keep.containsKey(p) || JobRules.parseSkill(p) == null) p,
    ];
    // 묶음 98 #501: 책으로 올린 단계는 남김 — 아래 단계부터 책 몫으로 다시 셈
    final marks = {..._jobs.marks};
    for (final b in _jobs.books) {
      final extra = marks[JobRules.bookLvKey(b)] ?? 0;
      if (extra > 0) marks[JobRules.bookFreeKey(b)] = JobRules.paidFor(1 + extra, freeFirst: true);
    }
    await _saveJobs(_jobs.copyWith(learned: keep, pending: pending, drill: const {}, marks: marks));
  }

  /// 묶음 86 #431: 예전 계정(직업마다 따로 받던 포인트)이 주머니보다 많이 썼으면 모두 돌려받은 상태로
  Future<void> _fitSkillPool() async {
    // 묶음 87 #434: 전직의 증표는 없앰 — 남은 기록도 지움 (돌려주는 것 없음)
    const tokenKeys = ['tokenFrom', 'tokensBought', 'tokensUsed', 'tokenShopWeek'];
    if (tokenKeys.any(_jobs.marks.containsKey)) {
      await _saveJobs(_jobs.copyWith(marks: {..._jobs.marks}..removeWhere((k, _) => tokenKeys.contains(k))));
    }
    // 묶음 93 #464: 쓴 포인트가 가진 것보다 많아도 그대로 둠 (남은 포인트 0 · 올리기만 막힘, 「포인트 다시 나누기」로 정리)
  }

  // ───────────── 묶음 86 #425: 조합 스킬북 (공용 스킬)

  /// 산 스킬북의 공용 스킬
  List<JobSkill> get commonSkills => [
        for (final (s, _) in JobRules.books)
          if (_jobs.books.contains(s.name)) s,
        for (final (s, _, _) in JobRules.rareBooks)
          if (_jobs.books.contains(s.name)) s,
      ];

  /// 묶음 97 #488: 조합에 나오는 보통 책 (그 막이 열린 것만)
  List<(JobSkill, int)> get shownBooks => [
        for (final b in JobRules.books)
          if (JobRules.bookAct(b.$1) <= oreAct) b,
      ];

  bool hasBook(JobSkill s) => _jobs.books.contains(s.name);

  /// 스킬북 사기 (Lv.15 각성 뒤 · 한 권 한 번만). 금화가 모자라면 false
  Future<bool> buyBook(JobSkill s) => _serial(() async {
        if (!_jobs.awakened || !JobRules.books.any((b) => b.$1 == s) || hasBook(s)) return false;
        if (JobRules.bookAct(s) > oreAct) return false;
        final price = JobRules.bookPrice(s);
        if (player.gold < price) return false;
        final t = await _todayRecord();
        await _save(t.copyWith(spends: DailyRecord.addCounts(t.spends, {Wallet.gold: price})));
        await _learnBook(s);
        return true;
      });

  /// 묶음 97 #488: 낡은 책장 20장으로 보통 책 한 권
  Future<bool> pagesForBook(JobSkill s) => _serial(() async {
        if (!_jobs.awakened || !JobRules.books.any((b) => b.$1 == s) || hasBook(s)) return false;
        if (JobRules.bookAct(s) > oreAct) return false;
        if (player.materialCount(MaterialId.oldPage) < JobRules.pagesPerBook) return false;
        final t = await _todayRecord();
        await _save(t.copyWith(
            spends: DailyRecord.addCounts(t.spends, {MaterialId.oldPage.name: JobRules.pagesPerBook})));
        await _learnBook(s);
        return true;
      });

  /// 묶음 97 #488 · 98 #501: 희귀 책 — 조각 10장으로 「책으로 만들기」 → 가방에 희귀 스킬북 (배우지 않음)
  Future<bool> makeRareBook(JobSkill s) => _serial(() async {
        final shard = JobRules.shardOf(s);
        final item = JobRules.rareItemOf(s);
        if (!_jobs.awakened || shard == null || item == null) return false;
        if (player.materialCount(shard) < JobRules.shardsPerBook) return false;
        final t = await _todayRecord();
        await _save(t.copyWith(spends: DailyRecord.addCounts(t.spends, {shard.name: JobRules.shardsPerBook})));
        await _grant(0, 0, {item: 1}, title: Materials.info(item).name);
        _notify();
        return true;
      });

  /// 가방에 든 그 희귀 스킬북 수
  int rareBookCount(JobSkill s) => switch (JobRules.rareItemOf(s)) {
        final m? => player.materialCount(m),
        null => 0,
      };

  /// 책으로 올린 단계 (포인트 밖, 다시 나누기에도 남음)
  int bookExtra(JobSkill s) => _jobs.marks[JobRules.bookLvKey(s.name)] ?? 0;

  /// 희귀 스킬북 「읽기」: 아직이면 배움(1단계) · 배웠으면 단계 +1 (5단계까지). 책은 없어짐
  bool canReadRareBook(JobSkill s) =>
      _jobs.awakened && rareBookCount(s) > 0 && (!hasBook(s) || skillLevel(s) < JobRules.maxSkillLevel);

  Future<bool> readRareBook(JobSkill s) => _serial(() async {
        final item = JobRules.rareItemOf(s);
        if (item == null || !canReadRareBook(s)) return false;
        final t = await _todayRecord();
        await _save(t.copyWith(spends: DailyRecord.addCounts(t.spends, {item.name: 1})));
        if (!hasBook(s)) {
          await _learnBook(s);
          return true;
        }
        final to = skillLevel(s) + 1;
        await _saveJobs(_jobs.copyWith(
          learned: {..._jobs.learned, s.name: to},
          marks: {
            ..._jobs.marks,
            JobRules.bookLvKey(s.name): bookExtra(s) + 1,
            JobRules.bookFreeKey(s.name): (_jobs.marks[JobRules.bookFreeKey(s.name)] ?? 0) + JobRules.stepCost(to),
          },
        ));
        _notify();
        return true;
      });

  Future<void> _learnBook(JobSkill s) async {
        await _saveJobs(_jobs.copyWith(
          books: [..._jobs.books, s.name],
          learned: {..._jobs.learned, s.name: math.max(1, _jobs.levelOf(s.name))},
        ));
        if (JobRules.skill(s).isBattle) await _fillLoadout('job:${s.name}');
        _notify();
  }

  /// 공용 생활 스킬 단계 (안 샀으면 0)
  int commonLevel(JobSkill s) => hasBook(s) ? skillLevel(s) : 0;

  /// 지금 쓸 수 있는 스킬 (주·보조 직업에서 배운 것). (스킬, 보조인지)
  List<(JobSkill, bool)> get jobSkills {
    if (!_jobs.awakened) return const [];
    return [
      if (mainJob case final m?)
        for (final s in JobRules.info(m).skills)
          if (skillLevel(s) > 0) (s, false),
      for (final j in subJobs)
        for (final s in JobRules.info(j).skills)
          if (skillLevel(s) > 0) (s, true),
      if (activePair?.skill case final s?) (s, false),
      for (final s in commonSkills) (s, false),
    ];
  }

  /// [places] 에서 쓰는 스킬 (전투 스킬은 전투 칸으로만)
  List<(JobSkill, bool)> skillsAt(Iterable<SkillPlace> places) {
    final set = places.toSet();
    final night = JobRules.isNight(_clock());
    return [
      for (final x in jobSkills)
        if (set.contains(JobRules.skill(x.$1).place) &&
            (JobRules.skill(x.$1).place != SkillPlace.nightMap || night))
          x,
    ];
  }

  bool _isSub(JobSkill s) {
    final mine = jobSkills.where((x) => x.$1 == s).toList();
    return mine.isNotEmpty && mine.every((x) => x.$2);
  }

  /// 이 스킬을 지금 쓰면 드는 MP (보조 1.5배, 생활 스킬은 단계마다 덜, 장인의 직감이면 절반)
  /// 묶음 75 #325: 스킬 숙련도 — 장인이면 MP −10% (스킬 포인트 단계와 곱해서)
  int skillCost(JobSkill s, {bool? sub}) {
    final base = JobRules.skillCost(s,
        sub: sub ?? _isSub(s),
        level: math.max(1, skillLevel(s)),
        half: s != JobSkill.artisanIntuition &&
            _jobs.hasPending(JobSkill.artisanIntuition));
    final f = skillFrac(s.name);
    if (f <= 0 || base <= 0) return base;
    return math.max(1, (base * (1 - MasteryRules.skillMpMax * f)).round());
  }

  /// 공격·전투 스킬 세기 (단계마다 더 세짐). 묶음 75 #325: 장인이면 +10%
  /// 묶음 85 #414: 직업 숙련 1점마다 +1%
  double skillPower(JobSkill s) =>
      JobRules.levelPower(math.max(1, skillLevel(s))) *
      (1 + MasteryRules.skillPowerMax * skillFrac(s.name)) *
      (JobRules.isCommon(s) ? 1.0 : jobDrillPower(JobRules.jobOf(s)));

  bool skillPending(JobSkill s) => _jobs.hasPending(s);
  bool skillTimedOn(JobSkill s) => _jobs.timedOn(s, _clock());

  /// 시간 스킬 남은 시간
  Duration? skillLeft(JobSkill s) {
    final u = _jobs.timed[s.name];
    if (u == null) return null;
    final left = u.difference(_clock());
    return left.isNegative ? null : left;
  }

  /// MP를 쓴다 (장인의 직감은 여기서 한 번 쓰고 지운다)
  Future<bool> _paySkill(JobSkill s, bool sub) async {
    final cost = skillCost(s, sub: sub);
    if (jobMp < cost) return false;
    final half = s != JobSkill.artisanIntuition &&
        _jobs.hasPending(JobSkill.artisanIntuition);
    await _saveJobs(_jobs.copyWith(
      mp: jobMp - cost,
      pending: half
          ? [
              for (final p in _jobs.pending)
                if (p != JobSkill.artisanIntuition.name) p,
            ]
          : null,
    ));
    await _npcTally(NpcTally.jobSkill); // 묶음 42: 세라 부탁
    return true;
  }

  /// 스킬을 쓴다 (「이번 ○○」·시간 스킬·바로 일어나는 스킬). 고르기가 필요한
  /// 스킬은 따로 부른다 (응급 수리·룬 새기기·광택 내기·의뢰 협상·간식 주머니·추적)
  Future<SkillUse> useJobSkill(JobSkill s) => _serial(() async {
        final mine = jobSkills.where((x) => x.$1 == s).toList();
        if (mine.isEmpty) return SkillUse.cannot;
        final sub = mine.every((x) => x.$2);
        final info = JobRules.skill(s);
        if (info.mode == SkillMode.battle) return SkillUse.cannot;
        if (info.mode == SkillMode.next && _jobs.hasPending(s)) {
          return SkillUse.already;
        }
        if (info.mode == SkillMode.timed && skillTimedOn(s)) {
          return SkillUse.already;
        }
        // 바로 일어나는 스킬은 쓸 수 있을 때만
        switch (s) {
          case JobSkill.cheer:
            if (!activeExpeditions.any((e) => e.petUid != null && !e.back)) {
              return SkillUse.cannot;
            }
          case JobSkill.lightResonance:
            if (!farewellDone || mp >= mpMax) return SkillUse.cannot;
          case JobSkill.eggWarm:
            if (!_pets.eggs.any((e) => e.incubatedAt != null && !eggReady(e))) {
              return SkillUse.cannot;
            }
          case JobSkill.firstAid:
            if (hp >= maxHp) return SkillUse.cannot;
          case JobSkill.bigPack:
            if (bigPackToday) return SkillUse.already;
          case JobSkill.sproutCare:
            if (sproutToday) return SkillUse.already;
          default:
            break;
        }
        if (jobMp < skillCost(s, sub: sub)) return SkillUse.notEnoughMp;
        await _paySkill(s, sub);
        final now = _clock();
        switch (info.mode) {
          case SkillMode.next:
            await _saveJobs(_jobs.copyWith(pending: [..._jobs.pending, s.name]));
          case SkillMode.timed:
            final marks = {..._jobs.marks};
            if (s == JobSkill.runTogether) {
              marks['runFrom'] = player.today?.steps ?? 0;
              marks['runGiven'] = 0;
            }
            final here = _lastFix?.point ?? fallbackCenter;
            if (here != null) {
              marks['${s.name}Lat'] = (here.lat * 1e6).round();
              marks['${s.name}Lng'] = (here.lng * 1e6).round();
            }
            await _saveJobs(_jobs.copyWith(
              timed: {..._jobs.timed, s.name: now.add(info.duration!)},
              marks: marks,
            ));
            _spotsKey = null;
          case SkillMode.instant:
            await _instantSkill(s);
          case SkillMode.battle:
          case SkillMode.passive:
            break;
        }
        await _skillUsedOnce(s); // 묶음 75 #325
        _notify();
        return SkillUse.ok;
      });

  Future<void> _instantSkill(JobSkill s) async {
    final now = _clock();
    switch (s) {
      case JobSkill.sproutCare:
        await _saveJobs(_jobs.copyWith(marks: {..._jobs.marks, 'sproutDay': sproutDayNum}));
      case JobSkill.cheer:
        // 원정 간 펫의 남은 시간 절반
        _vitals = _vitals.copyWith(expeditions: [
          for (final e in _vitals.expeditions)
            e.petUid != null && !e.back
                ? e.shortened(e.returnAt.difference(now) ~/ 2, now)
                : e,
        ]);
        await _saveVitals();
      case JobSkill.lightResonance:
        final add = (mpMax * JobRules.resonance * skillPower(s)).round();
        _vitals = _vitals.copyWith(mp: math.min(mpMax, mp + add), mpAt: now);
        await _saveVitals();
      case JobSkill.eggWarm:
        // 품은 알 하나의 남은 부화 시간 절반 (광고와 따로)
        var done = false;
        await _savePets(_pets.copyWith(eggs: [
          for (final e in _pets.eggs)
            if (!done && e.incubatedAt != null && !eggReady(e))
              () {
                done = true;
                final left =
                    e.incubatedAt!.add(PetRules.hatchTime).difference(now);
                return e.incubate(e.incubatedAt!.subtract(left ~/ 2));
              }()
            else
              e,
        ]));
      case JobSkill.firstAid:
        final add = (maxHp * JobRules.firstAid).round();
        _vitals =
            _vitals.copyWith(hp: math.min(maxHp, hp + add), lastMaxHp: maxHp);
        await _saveVitals();
      case JobSkill.bigPack:
        await _saveJobs(_jobs.copyWith(marks: {
          ..._jobs.marks,
          'bigPackDay': int.parse(DailyRecord.dayKeyOf(now).replaceAll('-', '')),
        }));
      default:
        break;
    }
  }

  /// 묶음 57 새싹 돌보기: 오늘 약초밭이 덜 걸어도 자람
  int get sproutDayNum {
    final t = _clock();
    return t.year * 10000 + t.month * 100 + t.day;
  }

  bool get sproutToday => _jobs.marks['sproutDay'] == sproutDayNum;

  /// 큰 짐 보따리를 오늘 썼는지 (오늘 하루 가방 칸 더)
  bool get bigPackToday =>
      _jobs.marks['bigPackDay'] ==
      int.parse(DailyRecord.dayKeyOf(_clock()).replaceAll('-', ''));

  /// 오늘 늘어난 가방 칸
  int get jobBagSlots => bigPackToday ? JobRules.bigPackSlots : 0;


  /// 전투 스킬: MP만 쓴다 (효과는 전투가 낸다). 쓸 수 없으면 false
  Future<bool> payBattleSkill(JobSkill s) async {
    final mine = jobSkills.where((x) => x.$1 == s).toList();
    if (mine.isEmpty) return false;
    final ok = await _paySkill(s, mine.every((x) => x.$2));
    // 금화 던지기: 금화가 조금 든다 (전투 안에서 날아간 금화)
    if (ok && s == JobSkill.coinToss) {
      final t = await _todayRecord();
      final g = math.min(player.gold, JobRules.coinTossGold.round());
      if (g > 0) {
        await _save(t.copyWith(
            spends: DailyRecord.addCounts(t.spends, {Wallet.gold: g})));
      }
    }
    return ok;
  }

  /// 써 둔 「이번 ○○」 스킬을 한 번 쓴다 (있었으면 true)
  Future<bool> _consumeSkill(JobSkill s) async {
    if (!_jobs.hasPending(s)) return false;
    await _saveJobs(_jobs.copyWith(pending: [
      for (final p in _jobs.pending)
        if (p != s.name) p,
    ]));
    return true;
  }

  /// 고르기가 필요한 스킬: MP를 쓰고 일을 한다
  Future<SkillUse> _paidAction(JobSkill s, Future<bool> Function() act) =>
      _serial(() async {
        final mine = jobSkills.where((x) => x.$1 == s).toList();
        if (mine.isEmpty) return SkillUse.cannot;
        final sub = mine.every((x) => x.$2);
        if (jobMp < skillCost(s, sub: sub)) return SkillUse.notEnoughMp;
        if (!await act()) return SkillUse.cannot;
        await _paySkill(s, sub);
        await _skillUsedOnce(s); // 묶음 75 #325
        _notify();
        return SkillUse.ok;
      });

  /// 룬 새기기: 코어 없이 금화 100으로 장비에 원하는 속성 (실패 없음, 이미 있으면 바꿈).
  /// 내 속성 점수는 오르지 않는다
  Future<SkillUse> runeCarve(String uid, Element e) =>
      _paidAction(JobSkill.runeCarve, () async {
        final item = _armory.byUid(uid);
        if (item == null || item.element == e) return false;
        if (player.gold < JobRules.runeCarveGold) return false;
        final t = await _todayRecord();
        await _save(t.copyWith(
            spends: DailyRecord.addCounts(
                t.spends, {Wallet.gold: JobRules.runeCarveGold})));
        await _saveArmory(_armory.replace(
            item.copyWith(element: e, elementLevel: item.elementLevel)));
        return true;
      });


  /// 의뢰 협상: 길드 의뢰 하나를 다른 의뢰로
  Future<SkillUse> negotiateErrand(int slot) =>
      _paidAction(JobSkill.negotiate, () => _swapGuildErrand(slot));

  /// 응급 수리: 장비 하나를 수리비 없이 바로
  Future<SkillUse> quickRepair(String uid) =>
      _paidAction(JobSkill.quickRepair, () async {
        final item = _armory.byUid(uid);
        if (item == null || item.durability >= EquipmentRules.maxDurability) {
          return false;
        }
        await _saveArmory(_armory.replace(
            item.copyWith(durability: EquipmentRules.maxDurability)));
        return true;
      });

  /// 간식 주머니: 펫 하나 친밀도 크게
  Future<SkillUse> snackPouch(String uid) =>
      _paidAction(JobSkill.snackPouch, () async {
        final pet = _pets.byUid(uid);
        if (pet == null || pet.bond >= PetRules.maxBond) return false;
        await _savePets(_pets.replace(pet.copyWith(
            bond: math.min(PetRules.maxBond,
                pet.bond + (JobRules.snackBond * skillPower(JobSkill.snackPouch)).round()))));
        return true;
      });

  /// 추적: 도감에서 만난 몬스터 하나가 잠시 뒤 근처에 (30분 동안)
  Future<SkillUse> trackMonster(MonsterId m) =>
      _paidAction(JobSkill.track, () async {
        if (!purifiedEver.contains(m)) return false;
        final here = _lastFix?.point ?? fallbackCenter;
        if (here == null) return false;
        final p = _clearSpotNear(here, near: true);
        final until = _clock().add(const Duration(minutes: 30));
        await _saveJobs(_jobs.copyWith(
          timed: {..._jobs.timed, JobSkill.track.name: until},
          marks: {
            ..._jobs.marks,
            'trackMonster': m.index,
            'trackLat': (p.lat * 1e6).round(),
            'trackLng': (p.lng * 1e6).round(),
          },
        ));
        return true;
      });

  // ───────────── 전투 칸 2개 (#198)
}
