part of '../app_controller.dart';

/// 스킬을 쓴 결과
enum SkillUse { ok, notEnoughMp, cannot, already }

/// 직업 각성·새 MP·직업 스킬 (묶음 30 #55·#183).
/// 수치는 모두 숨은 규칙. 화면에는 MP 막대·숫자와 스킬 비용만.
extension JobOps on AppController {
  JobState get jobState => _jobs;

  /// 직업 각성을 마쳤는지 (길드·직업·MP·마나 물약이 보인다)
  bool get jobsOpen => _jobs.awakened;

  /// Lv.15 직업 각성을 보여 줄 때인지 (이별 컷신이 먼저)
  bool get jobAwakenPending =>
      (!_jobs.awakened || _jobs.repick) &&
      player.level.level >= JobRules.awakenLevel &&
      !farewellPending &&
      !inTutorial;

  Future<void> _saveJobs(JobState j) async {
    _jobs = j;
    await _saveJson(AppController._jobsKey, j.toJson());
    _notify();
  }

  // ───────────── 열린 직업

  /// 숨은 직업 조건 (묶음 31 #193: 밤 걸음 누적 · 정령+첫 펫 날 수와 첫 펫 친밀도)
  Set<JobId> get _hiddenJobs {
    final out = <JobId>{};
    var night = 0;
    var ash = 0;
    for (final d in _history) {
      night += d.nightSteps;
      ash += d.counters['ashClone'] ?? 0;
    }
    if (night >= JobRules.nightWalkerSteps) out.add(JobId.nightWalker);
    final spiritDays = spiritMemory?.days ?? (farewellDone ? 0 : awakenedDays);
    final first = firstPet;
    var petDays = 0;
    if (first != null) {
      final b = first.bornAt, now = _clock();
      petDays = DateTime(now.year, now.month, now.day)
              .difference(DateTime(b.year, b.month, b.day))
              .inDays +
          1;
    }
    if (first != null &&
        first.bond >= PetRules.maxBond &&
        spiritDays + petDays >= JobRules.gateHeirDays) {
      out.add(JobId.gateHeir);
    }
    // 묶음 77 #345: 잿빛 사냥꾼 = 2막 잿빛 분신 모두 + 잿빛 몬스터 500마리
    var ashKills = 0;
    for (final d in _history) {
      d.huntCounts.forEach((k, v) {
        if (k.startsWith('ash')) ashKills += v;
      });
    }
    if (ash > 0 &&
        _act2.beaten >= Act2Rules.avatars.length &&
        ashKills >= JobPairRules.ashHunterKills) {
      out.add(JobId.ashHunter);
    }
    final masters = Mastery.values
        .where((m) => masteryStage(m) == MasteryStage.master)
        .length;
    if (masters >= JobPairRules.allCrafterMasters) out.add(JobId.allCrafter);
    // 묶음 57 #249: 탐험형 히든 (게임엔 조건을 보여 주지 않음)
    // 묶음 102 #530: 탐험가 · 순례자 · 고고학자 지움
    var dungeons = 0, errands = 0;
    for (final d in _history) {
      dungeons += d.dungeonRuns.where((r) => r.cleared).length;
      errands += d.counters['errandDone'] ?? 0; // 조합 의뢰 · 마을 사람 쪽지 모두
    }
    if (dungeons >= JobPairRules.adventurerDungeons && errands >= JobPairRules.adventurerQuests) {
      out.add(JobId.adventurer);
    }
    return out;
  }

  /// 길드 「곧 열릴 것 같은 직업」 (#192): 아직 없는 기본·복합 직업 중 가까운 2~3개
  List<JobId> get nearJobs => JobRules.nearJobs(masteryOf, _jobs.ownedJobs);

  /// 묶음 90 #450: 아직 없는 직업이 열리기까지 (0~1)
  double jobProgress(JobId j) => JobRules.progressOf(masteryOf, j);

  /// 지금 조건을 채운 직업
  Set<JobId> get unlockedJobs => {
        ...JobPairRules.combat,
        ...JobPairRules.craft,
        for (final j in _hiddenJobs)
          if (JobPairRules.hidden.contains(j)) j,
        // 예전 기록에서 열려 있던 히든은 열린 채로
        for (final j in _jobs.ownedJobs)
          if (JobPairRules.hidden.contains(j)) j,
      };

  /// 추천 직업 (묶음 57): 가장 높은 큰 숙련도 → 직업. 전투면 무기로, 걷기·탐험이면 다음 숙련도
  JobId get recommendedJob {
    final byValue = [...Mastery.values]..sort((a, b) => masteryOf(b).compareTo(masteryOf(a)));
    return JobPairRules.recommend(
        byValue, MasteryRules.weaponKind(_armory.wornIn(EquipSlot.weapon)?.base));
  }

  /// 묶음 76 #340: 추천 이유 한 문장 (recommendedJob 과 같은 기준)
  String get recommendReason {
    final byValue = [...Mastery.values]..sort((a, b) => masteryOf(b).compareTo(masteryOf(a)));
    final weapon = MasteryRules.weaponKind(_armory.wornIn(EquipSlot.weapon)?.base);
    for (final m in byValue) {
      switch (m) {
        case Mastery.smith:
          return '지금까지 대장일을 가장 많이 했어요';
        case Mastery.harvest:
          return '지금까지 채집을 가장 많이 했어요';
        case Mastery.alchemy:
          return '지금까지 물약을 가장 많이 했어요';
        case Mastery.trade:
          return '지금까지 장사와 의뢰를 가장 많이 했어요';
        case Mastery.spirit:
          return '지금까지 정령 · 펫과 가장 많이 함께했어요';
        case Mastery.combat:
          final w = MasteryRules.weaponLabels[weapon];
          return w == null
              ? '지금까지 전투를 가장 많이 했어요'
              : '지금까지 전투를 가장 많이 했고, ${josa(w, '을/를')} 들고 있어요';
        case Mastery.walk:
          continue;
      }
    }
    return '지금까지 전투를 가장 많이 했어요';
  }

  /// 얻은 직업 (얻은 순서, 새것이 맨 위)
  List<JobId> get ownedJobs => [
        for (final s in _jobs.owned.reversed)
          if (JobRules.parse(s) case final j?) j,
      ];

  JobId? get mainJob => _jobs.mainJob;

  /// 묶음 76 #307: 주인공 그림 직업 이름 ('warrior' …, 직업 각성 전이면 null)
  String? get heroJobArt => JobRules.heroArtJob(mainJob)?.name;
  List<JobId> get subJobs => _jobs.subJobs;
  /// 묶음 57: 보조는 한 칸
  /// 묶음 77 #357: Lv.20부터 (그 전엔 보조 · 이명 · 각인이라는 말도 보이지 않음)
  int get subJobSlots => player.level.level >= JobPairRules.subJobLevel ? 1 : 0;
  bool get subJobsOpen => subJobSlots > 0;

  /// 화면에 보이는 주 직업 이름 (견습이면 「견습 ○○」)
  String? get mainJobLabel {
    final j = mainJob;
    if (j == null || !jobsOpen) return null;
    final n = JobRules.info(j).name;
    return _jobs.apprentice ? '견습 $n' : n;
  }

  /// 길드 목록에서 처음 보는 직업인지 (한 번 빛남)
  bool jobIsNew(JobId j) => !_jobs.seen.contains(j.name);

  Future<void> markJobsSeen() async {
    final all = {..._jobs.seen, ..._jobs.owned};
    if (all.length == _jobs.seen.length) return;
    await _saveJobs(_jobs.copyWith(seen: all.toList()));
  }

  /// Lv.15 직업 각성: 주 직업 하나와 보조 직업(없어도 됨)을 고른다. MP 가득
  Future<bool> awakenJob(JobId main, {List<JobId> subs = const []}) =>
      _serial(() async {
        final again = _jobs.awakened && _jobs.repick;
        if (_jobs.awakened && !again) return false;
        final open = unlockedJobs;
        if (!open.contains(main)) return false;
        final owned = <String>[
          for (final j in JobPairRules.all)
            if (open.contains(j)) j.name,
        ];
        final s = [
          for (final x in subs)
            if (x != main && open.contains(x)) x.name,
        ].take(1).toList();
        final today = player.today;
        await _saveJobs(_jobs.copyWith(
          awakened: true,
          owned: owned,
          main: main.name,
          subs: s,
          apprentice: false,
          repick: false,
          clearMp: !again,
          stepsDay: again ? null : today?.dayKey,
          stepsCounted: again ? null : today?.steps ?? 0,
        ));
        await _checkPair();
        await _checkSkillPage();
        await _npcUse(Npc.sera);
        return true;
      });

  /// 숙련도가 오르면 새 직업이 열리고, 견습이 떨어진다
  Future<void> _checkJobs() async {
    if (!_jobs.awakened) return;
    final open = unlockedJobs;
    final owned = {..._jobs.owned};
    final fresh = [
      for (final j in JobPairRules.all)
        if (open.contains(j) && !owned.contains(j.name)) j,
    ];
    var apprentice = _jobs.apprentice;
    final notes = [..._jobs.newJobs];
    if (apprentice && mainJob != null && open.contains(mainJob)) {
      apprentice = false;
      notes.add('done:${mainJob!.name}');
    }
    if (fresh.isEmpty && apprentice == _jobs.apprentice) return;
    for (final j in fresh) {
      notes.add(j.name);
      _mastery = _mastery.copyWith(pending: [
        ..._mastery.pending,
        JobRules.newJobLine(JobRules.info(j).name),
      ]);
    }
    if (fresh.isNotEmpty) unawaited(_saveMastery());
    await _saveJobs(_jobs.copyWith(
      owned: [..._jobs.owned, for (final j in fresh) j.name],
      apprentice: apprentice,
      newJobs: notes,
    ));
  }

  /// 방금 꺼낸 직업 소식의 문장 그림 (묶음 35, 숙련 스킬 띠면 null)
  String? get jobNoticeArt => _jobNoticeArt;

  /// 위쪽 띠로 알릴 새 직업 소식 (한 번 꺼내면 지운다)
  String? takeJobNotice() {
    _jobNoticeArt = null;
    if (_jobs.newJobs.isEmpty) return null;
    // 직업 소식 먼저, 숙련 스킬 띠는 그다음
    var i = _jobs.newJobs.indexWhere((n) => !n.startsWith('ms:'));
    if (i < 0) i = 0;
    final first = _jobs.newJobs[i];
    _jobs = _jobs.copyWith(newJobs: [..._jobs.newJobs]..removeAt(i));
    unawaited(_saveJson(AppController._jobsKey, _jobs.toJson()));
    if (first.startsWith('ms:')) {
      // 'ms:<개수>:<이름>'
      final parts = first.split(':');
      final n = int.tryParse(parts[1]) ?? 1;
      final name = parts.sublist(2).join(':');
      return n > 1
          ? '숙련 스킬을 익혔어요 · $name 외 ${n - 1}개'
          : '숙련 스킬을 익혔어요 · $name';
    }
    if (first == 'deep') {
      final s = subJobs.isEmpty ? null : subJobs.first;
      _jobNoticeArt = s == null ? null : 'assets/images/job_${s.name}.webp';
      return '보조 각인 2단계 — 이명이 더 깊어졌어요';
    }
    if (first.startsWith('pair:')) {
      final p = JobPairRules.specialById(first.substring(5));
      _jobNoticeArt = p == null ? null : 'assets/images/${TitleRules.asset(TitleRules.pairTitles.firstWhere((t) => t.name.toLowerCase() == 'pair${p.id.toLowerCase()}'))}.webp';
      return p == null ? null : '숨은 이명을 찾았어요 · ${p.name}';
    }
    if (first.startsWith('done:')) {
      final j = JobRules.parse(first.substring(5));
      _jobNoticeArt = j == null ? null : 'assets/images/job_${j.name}.webp';
      return j == null ? null : '견습을 마쳤어요 · 이제 ${JobRules.info(j).name}예요!';
    }
    final j = JobRules.parse(first);
    _jobNoticeArt = j == null ? null : 'assets/images/job_${j.name}.webp';
    return j == null ? null : '새 직업을 얻었어요 · ${JobRules.info(j).name}';
  }

  bool get hasJobNotice => _jobs.newJobs.isNotEmpty;

  // ───────────── 고유 기술 세기

  /// 직업 [j] 의 고유 기술 세기 (0 없음 · 보조·견습 ½ · 주 1)
  double jobTrait(JobId j) {
    if (!_jobs.awakened) return 0;
    if (_jobs.main == j.name) {
      return _jobs.apprentice ? JobRules.apprenticeTrait : JobRules.mainTrait;
    }
    if (_jobs.subs.contains(j.name)) {
      final all = _jobs.main == JobId.allCrafter.name ||
          _jobs.subs.contains(JobId.allCrafter.name);
      return all ? JobRules.mainTrait : JobRules.subTrait;
    }
    return 0;
  }

  /// 숙련도가 쌓이는 배율 (주 ×1.5 · 보조 ×1.2)
  double jobGrowth(Mastery m) {
    if (!_jobs.awakened) return 1;
    var g = 1.0;
    final main = mainJob;
    if (main != null && JobRules.info(main).masteries.contains(m)) {
      g = JobRules.mainGrowth;
    }
    for (final s in subJobs) {
      if (JobRules.info(s).masteries.contains(m)) {
        g = math.max(g, JobRules.subGrowth);
      }
    }
    return g;
  }

  /// [chance] 에 직업 세기를 곱해 한 번 굴린다 (0이면 굴리지 않음)
  /// 묶음 57: 옛 직업 고유 기술을 이어받은 숨은 짝이면 주 직업처럼 (묶음 103: 직업 대신 짝 id로)
  double pairTrait(String id) {
    if (!_jobs.awakened) return 0;
    final sp = activePair;
    return sp != null && sp.trait && sp.id == id ? JobRules.mainTrait : 0;
  }

  bool _pairRoll(String id, double chance) {
    final t = pairTrait(id);
    return t > 0 && _random.nextDouble() < chance * t;
  }

  bool _jobRoll(JobId j, double chance) {
    final t = jobTrait(j);
    return t > 0 && _random.nextDouble() < chance * t;
  }

  // ───────────── 새 MP

  /// 최대 MP = 30 + 지능 × 2
  int get jobMpMax => (JobRules.maxMp((combatStats + gear.stats).intellect) *
          (1 + JobPairRules.mageMp * jobTrait(JobId.mage)))
      .round();

  int get jobMp => math.min(jobMpMax, math.max(0, _jobs.mp ?? jobMpMax));

  Future<void> _setJobMp(int v) =>
      _saveJobs(_jobs.copyWith(mp: v.clamp(0, jobMpMax)));

  /// 여관 휴식·레벨업에 가득
  Future<void> _fillJobMp() async {
    if (!_jobs.awakened || _jobs.mp == null) return;
    await _saveJobs(_jobs.copyWith(clearMp: true));
  }

  /// 걸으면 1,000보마다 최대 MP의 10%
  Future<void> _jobSteps() async {
    if (!_jobs.awakened) return;
    final today = player.today;
    if (today == null) return;
    final day = today.dayKey;
    final counted = _jobs.stepsDay == day ? _jobs.stepsCounted : 0;
    if (passengerMode) {
      if (_jobs.stepsDay != day || counted < today.steps) {
        await _saveJobs(_jobs.copyWith(
            stepsDay: day, stepsCounted: math.max(counted, today.steps)));
      }
      return;
    }
    final units = (today.steps - counted) ~/ JobRules.mpStepUnit;
    if (units <= 0) {
      if (_jobs.stepsDay != day) {
        await _saveJobs(_jobs.copyWith(stepsDay: day, stepsCounted: 0));
      }
      return;
    }
    final gain = (jobMpMax *
            JobRules.mpPerUnit *
            (1 + JobPairRules.mageMpFill * jobTrait(JobId.mage)) *
            units)
        .round();
    await _saveJobs(_jobs.copyWith(
      mp: math.min(jobMpMax, jobMp + gain),
      stepsDay: day,
      stepsCounted: counted + units * JobRules.mpStepUnit,
    ));
  }

  // ───────────── 직업 스킬 (묶음 31 #195·#196: 트리·포인트·단계)

}
