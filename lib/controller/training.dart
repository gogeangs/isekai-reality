part of '../app_controller.dart';

/// 하루 훈련 결과
class DailyTrainingResult {
  const DailyTrainingResult({required this.cleared, required this.got});

  /// 넘긴 판 (0~3)
  final int cleared;

  /// 받은 것 글 ('금화 70' 등)
  final List<String> got;
}

/// 시련 결과
class TrialResult {
  const TrialResult({
    required this.floors,
    required this.best,
    required this.newBest,
    required this.marks,
    required this.got,
    this.title = false,
  });

  /// 이번에 넘긴 판
  final int floors;

  /// 이번 주 최고
  final int best;
  final bool newBest;

  /// 이번에 처음 넘긴 보상 판 (5 · 10 · 15)
  final List<int> marks;
  final List<String> got;

  /// 처음 15판을 넘겨 칭호를 받았는지
  final bool title;
}

/// #557 동료 훈련 결과 (결과 창)
class AllyTrainResult {
  const AllyTrainResult({
    required this.id,
    required this.name,
    required this.levelUp,
    this.stat,
    this.statPlus = 0,
    this.skill,
  });

  final String id;
  final String name;

  /// 레벨이 올랐는지 (숫자는 안 보임)
  final bool levelUp;

  /// 오른 능력치 칸 (0 힘 · 1 체력 · 2 민첩 · 3 지능) · 오른 양
  final int? stat;
  final int statPlus;

  /// 거저 배운 스킬 이름
  final String? skill;
}

/// 마을 새 건물 「훈련장」: 연습 · 하루 훈련 · 펫 훈련 · 시련.
/// 경험치는 주지 않는다. 훈련 전투는 HP가 가득 찬 채 시작하고, 끝나도 지금 HP·장비 내구도는 그대로
/// (시련에서 마신 물약만 쓴다)
extension TrainingOps on AppController {
  TrainingState get training => _training;

  /// Lv.13에 열림
  bool get trainingOpen => player.level.level >= TrainingRules.openLevel;

  String get _trainingWeek =>
      DailyRecord.dayKeyOf(TownRules.weekStart(_clock()));

  /// 오늘 하루 훈련을 다 했는지 (훈련장 ★2 → 한 번 더)
  bool get dailyTrainingDone =>
      _training.dailyDay == _today &&
      (!_star(Building.training, 2) || _buildings.trainExtraDay == _today);

  /// 오늘 첫 하루 훈련을 했고, 한 번 더 남았는지 (훈련장 ★2)
  bool get dailyTrainingExtra =>
      _training.dailyDay == _today && !dailyTrainingDone;
  bool get trialDoneToday => _training.trialDay == _today;
  bool get petTrainedToday => _training.petDay == _today;

  /// 오늘 하루 훈련을 아직 안 했는지 (마을 이름표 · 상태 탭 작은 점)
  bool get trainingDailyPending =>
      trainingOpen && !dailyTrainingDone && !inTutorial && !guideTourActive;

  /// 이번 주 시련 최고 판 · 받은 보상 판
  int get trialBestThisWeek =>
      _training.trialWeek == _trainingWeek ? _training.trialBest : 0;
  List<int> get trialMarksThisWeek =>
      _training.trialWeek == _trainingWeek ? _training.trialMarks : const [];

  /// 지금까지 가장 많이 넘긴 판
  int get trialEver => _training.trialEver;

  // ───────────── 전투 만들기

  Battle _trainingBattle(List<Foe> floors,
      {bool potions = false, bool telegraphs = true, bool sim = false}) {
    final p = player;
    return _withJob(sim: sim, Battle.forPlayer(
      level: p.level.level,
      stats: combatStats,
      floors: floors,
      rng: _random,
      // 훈련은 HP가 가득 찬 채 시작 (지금 HP는 그대로 둔다)
      startHp: maxHp,
      skillChargeTicks: _skillTicks(p),
      gear: gear,
      power: combatPower() * jobPower,
      petSkill: companionPet?.skill,
      petAdult: companionPet?.adult ?? false,
      petResonant: companionPet != null && petResonant(companionPet!),
      potions: potions ? battlePotions : const [],
      autoHp: potions ? _alc.autoHp : 0,
      autoCure: potions ? _alc.autoCure : false,
      resist: activeResists,
      skillElement: companionPet?.element,
      mainElement: mainElement,
      weaponPotion: weaponPotionElement,
      telegraphs: telegraphs,
      heroSkills: true,
    ));
  }

  // ───────────── ① 연습 (언제든)

  /// 허수아비 연습: 쓰러지지 않고 때리지 않는다. HP·내구도·MP·기력·보상 모두 그대로
  Battle? startPractice(DummyKind kind, {Element? element}) {
    if (!trainingOpen) return null;
    // 허수아비는 때리지 않으니 큰 공격 예고(막기)도 없음
    final b = _trainingBattle(
        [TrainingRules.practiceFoe(kind, player.level.level, element: element)],
        telegraphs: false,
        // #581 연습은 MP도 그대로 (마음 다잡기도 안 참)
        sim: true);
    b.practice = true;
    return b;
  }

  /// 연습을 마침: 가렌 부탁 셈(강타 · 방어 태세 · 스킬)과 친해지기 + 연습 기록
  Future<PracticeResult> finishPractice(Battle b, {DummyKind kind = DummyKind.normal, Element? element}) async {
    if (b.bashes > 0) await _npcTally(NpcTally.practiceBash);
    if (b.stances > 0) await _npcTally(NpcTally.practiceStance);
    if (b.skillsUsed > 0) await _npcTally(NpcTally.practiceSkill);
    await _npcUse(Npc.garen);
    // 연습은 스킬 숙련도 0.2 · 스킬마다 하루 2까지
    var skillFull = false;
    if (!b.skillsCounted) {
      b.skillsCounted = true;
      skillFull = await gainSkillUses(b.skillUses, practice: true);
    }
    final secs = TrainingRules.practiceSeconds(b.ticks);
    final dps = TrainingRules.practiceDps(b.practiceDealt, b.ticks);
    final key = TrainingRules.practiceKey(kind, element);
    final best = _training.practiceBest[key] ?? 0;
    final record = secs > TrainingRules.practiceRecordSec && dps > best;
    if (record) {
      await _saveTraining(_training.copyWith(practiceBest: {..._training.practiceBest, key: dps}));
    }
    return PracticeResult(
      total: b.practiceDealt,
      seconds: secs,
      dps: dps,
      max: b.practiceMax,
      critRate: b.practiceStrikes == 0 ? 0 : b.practiceCrits / b.practiceStrikes,
      bashes: b.bashes,
      skills: b.skillsUsed,
      best: best,
      newRecord: record,
      skillFull: skillFull,
    );
  }

  // ───────────── ② 하루 훈련 (하루 1번 · 3판)

  /// 하루 훈련을 시작한다 (시작하면 오늘 몫을 쓴다)
  Future<Battle?> startDailyTraining() => _serial(() async {
        if (!trainingOpen || dailyTrainingDone) return null;
        if (_training.dailyDay == _today) {
          await _saveBuildings(_buildings.copyWith(trainExtraDay: _today));
        } else {
          await _saveTraining(_training.copyWith(dailyDay: _today));
        }
        return _trainingBattle(TrainingRules.dailyFoes(player.level.level));
      });

  /// 하루 훈련이 끝났을 때: 넘긴 판까지 금화 · 전투 숙련도 + 세 판 다 넘기면 가끔 재료
  Future<DailyTrainingResult> finishDailyTraining(Battle b) =>
      _serial(() async {
        final n = b.purified.length.clamp(0, 3);
        final gifts = <String, int>{};
        if (n > 0) {
          final gold = TrainingRules.dailyGold.take(n).fold<int>(0, (t, g) => t + g);
          gifts[Wallet.gold] = (gold * garenGold).round();
          await gainMastery(Mastery.combat, TrainingRules.dailyMastery * n);
        }
        if (n >= 3 && _random.nextDouble() < TrainingRules.dailyMatChance) {
          final m = TrainingRules.dailyMats[_random.nextInt(TrainingRules.dailyMats.length)];
          gifts[m.name] = 1 + _random.nextInt(2);
        }
        final got = gifts.isEmpty ? <String>[] : await _applyGifts(gifts);
        await _npcTally(NpcTally.dailyTraining);
        await _npcUse(Npc.garen);
        // 가렌 — 하루 훈련 3판을 넘겼을 때
        if (n >= 3) await _smallTrigger(Npc.garen);
        _notify();
        return DailyTrainingResult(cleared: n, got: got);
      });

  // ───────────── ③ 펫 훈련 (하루 1번 · 8시간)

  /// 훈련 중인 펫인지
  bool petInTraining(String? uid) =>
      uid != null && _training.petUid == uid && petTrainingLeft(uid) != null;

  /// 훈련이 끝날 때까지 남은 시간 (훈련 중이 아니면 null)
  Duration? petTrainingLeft(String uid) {
    if (_training.petUid != uid) return null;
    final end = _training.petEnd;
    if (end == null) return null;
    final left = end.difference(_clock());
    return left > Duration.zero ? left : null;
  }

  /// 지금 훈련 중인 펫
  Pet? get trainingPet {
    final uid = _training.petUid;
    return uid == null ? null : _pets.byUid(uid);
  }

  /// 맡길 수 없는 이유 (맡길 수 있으면 null)
  String? petTrainingBlock(Pet p) {
    if (isAway(p.uid)) return '원정 중';
    if (petTiredLeft(p.uid) != null) return '지쳐서 쉬는 중';
    return null;
  }

  /// 펫 하나를 맡긴다 (8시간 뒤 펫 경험치)
  Future<bool> startPetTraining(String uid) => _serial(() async {
        if (!trainingOpen || petTrainedToday || _training.petUid != null) {
          return false;
        }
        final p = _pets.byUid(uid);
        if (p == null || petTrainingBlock(p) != null) return false;
        final end = _clock().add(TrainingRules.petTime);
        await _saveTraining(
            _training.copyWith(petUid: uid, petEnd: end, petDay: _today));
        unawaited(notifier?.schedule(NotifyId.petTraining, end, '펫 훈련',
            '${josa(p.name, '이/가')} 훈련을 마쳤어요'));
        await _npcUse(Npc.garen);
        _notify();
        return true;
      });

  /// 끝난 펫 훈련을 마무리한다 (펫 경험치 · 위쪽 띠 한 번)
  Future<void> _settlePetTraining() async {
    final uid = _training.petUid;
    final end = _training.petEnd;
    if (uid == null || end == null || _clock().isBefore(end)) return;
    final p = _pets.byUid(uid);
    await _saveTraining(_training.copyWith(clearPet: true));
    if (p == null) return;
    // 훈련장 ★3 → 펫 훈련 효과 조금 더 (숨김)
    await _givePetExp(
        uid,
        _star(Building.training, 3)
            ? (TrainingRules.petExp * BuildingRules.petTraining).round()
            : TrainingRules.petExp);
    await _npcTally(NpcTally.petTraining);
    _petTrainedNotice = p.name;
    _notify();
  }

  /// 방금 훈련을 마친 펫 이름 (한 번만)
  String? takePetTrainedNotice() {
    final n = _petTrainedNotice;
    _petTrainedNotice = null;
    return n;
  }

  // ───────────── ⑤ 동료 훈련 (#557 · 3막 · 하루 한 번 · 8시간 · 훈련장 ★2 두 명)

  /// 동료 훈련 칸이 보이는지 (3막이 열린 뒤)
  bool get allyTrainingOpen => trainingOpen && act3Open;

  int get allyTrainPerDay => BuildingRules.allyTrainPerDay(buildingsOpen ? buildingStar(Building.training) : 1);

  /// 오늘 더 맡길 수 있는 수
  int get allyTrainLeftToday =>
      math.max(0, allyTrainPerDay - (_training.allyDay == _today ? _training.allyStarts : 0));

  /// 훈련이 끝날 때까지 남은 시간 (훈련 중이 아니면 null)
  Duration? allyTrainingLeft(String id) {
    final end = _training.allyEnds[id];
    if (end == null) return null;
    final left = end.difference(_clock());
    return left > Duration.zero ? left : null;
  }

  bool allyInTraining(String id) => allyTrainingLeft(id) != null;

  /// 훈련을 마치고 아직 받지 않은 동료
  bool allyTrainReady(String id) => _training.allyEnds.containsKey(id) && !allyInTraining(id);

  /// 훈련 중이거나 받기를 기다리는 동료 id
  List<String> get allyTrainIds => _training.allyEnds.keys.toList();

  int allyTrainGold(AllyData a) => TrainingRules.allyGold(a.level);

  /// 맡길 수 없는 이유 (맡길 수 있으면 null)
  String? allyTrainBlock(AllyData a) {
    if (allyInTraining(a.id)) return '훈련 중';
    if (allyTrainReady(a.id)) return '훈련을 마쳤어요';
    if (escortAllies[a.id] case final until?) return '호위 중 · ${math.max(1, (until.difference(_clock()).inSeconds + 59) ~/ 60)}분';
    if (cartAllies.contains(a.id)) return '마차 임무 중';
    if (allyTrainLeftToday <= 0) return '오늘 훈련은 다 했어요';
    if (player.gold < allyTrainGold(a)) return '금화가 모자라요';
    return null;
  }

  /// 동료 하나를 맡긴다 (파티에 있으면 빼고)
  Future<bool> startAllyTraining(String id) => _serial(() async {
        final a = _act3.ally(id);
        if (!allyTrainingOpen || a == null || allyTrainBlock(a) != null) return false;
        final gold = allyTrainGold(a);
        final today = await _todayRecord();
        await _save(today.copyWith(spends: DailyRecord.addCounts(today.spends, {Wallet.gold: gold})));
        final end = _clock().add(TrainingRules.allyTime);
        final starts = (_training.allyDay == _today ? _training.allyStarts : 0) + 1;
        await _saveTraining(_training.copyWith(
          allyEnds: {..._training.allyEnds, id: end},
          allyDay: _today,
          allyStarts: starts,
        ));
        if (_act3.party.contains(id)) {
          _act3 = _act3.copyWith(party: [
            for (final p in _act3.party)
              if (p != id) p
          ]);
          await _saveAct3();
        }
        unawaited(notifier?.schedule(NotifyId.allyTraining + (starts - 1).clamp(0, 1), end, '동료 훈련',
            '${josa(a.name, '이/가')} 훈련을 마쳤어요 · 훈련장에서 데려가요'));
        await _npcUse(Npc.garen);
        _notify();
        return true;
      });

  /// 경험치를 더함: 내 레벨까지 오르고, 막히면 [keep] 이면 쌓아 둠 (예전에 쌓아 둔 건 늘 이어서 씀)
  AllyData _allyGrow(AllyData a, int gain, {bool keep = false}) {
    final cap = player.level.level;
    var lv = a.level, xp = a.exp + a.bank + gain;
    while (lv < cap && xp >= Act3Rules.allyExpToNext(lv)) {
      xp -= Act3Rules.allyExpToNext(lv);
      lv++;
    }
    var bank = 0;
    if (lv >= cap) {
      bank = keep ? xp : math.min(xp, a.bank);
      xp = 0;
    }
    return a.copyWith(level: math.max(a.level, lv), exp: xp, bank: bank);
  }

  /// 방금 훈련을 마친 동료 이름 (동료마다 한 번만)
  List<String> takeAllyTrainedNotice() => [
        for (final id in _training.allyEnds.keys)
          if (allyTrainReady(id) && _allyTrainNoticed.add(id))
            if (_act3.ally(id) case final a?) a.name,
      ];

  /// 다음에 거저 열 수 있는 스킬 칸 (앞 칸이 열린 것 · 이야기로 잠긴 칸은 빼고). 없으면 null
  int? _nextFreeSkill(AllyData a) {
    for (final slot in const [0, 1, 2, 3]) {
      if (a.skills.contains(slot)) continue;
      if (a.isStory &&
          Act3Rules.lockedByQuest(StoryAlly.values.byName(a.story!), slot) &&
          !allyQuestDone(StoryAlly.values.byName(a.story!))) {
        continue;
      }
      final pre = switch (slot) {
        1 || 2 => a.skills.contains(0),
        3 => a.skills.contains(1) && a.skills.contains(2),
        _ => true,
      };
      if (pre) return slot;
    }
    return null;
  }

  /// 훈련을 마친 동료를 데려온다 (결과 창). [rng] 는 시험용
  Future<AllyTrainResult?> claimAllyTraining(String id, {math.Random? rng}) => _serial(() async {
        if (!allyTrainReady(id)) return null;
        final r = rng ?? _random;
        final ends = {..._training.allyEnds}..remove(id);
        await _saveTraining(_training.copyWith(allyEnds: ends));
        final a = _act3.ally(id);
        if (a == null) return null;
        final share = TrainingRules.allyExpShare *
            (buildingsOpen && _star(Building.training, 3) ? BuildingRules.allyTraining : 1);
        final gain = (Act3Rules.allyExpToNext(a.level) * share * Act3Rules.allyCatchUp(a.level, player.level.level)).round();
        var b = _allyGrow(a, gain, keep: true);
        int? stat;
        var plusN = 0;
        String? skill;
        final room = TrainingRules.allyPlusMax - b.plusTotal;
        void addStat() {
          if (room <= 0) return;
          stat = r.nextInt(4);
          plusN = math.min(room, r.nextDouble() < TrainingRules.allyStatTwo ? 2 : 1);
          final p = [...b.plus];
          p[stat!] += plusN;
          b = b.copyWith(plus: p);
        }

        if (r.nextDouble() < TrainingRules.allySkillChance) {
          final slot = _nextFreeSkill(b);
          if (slot != null) {
            b = b.copyWith(skills: [...b.skills, slot]..sort(), freeSkills: [...b.freeSkills, slot]);
            final list = allySkills(b);
            skill = slot < list.length ? list[slot].name : null;
          } else {
            addStat();
          }
        } else if (r.nextDouble() < TrainingRules.allyStatChance) {
          addStat();
        }
        _act3 = _act3.replaceAlly(b);
        await _saveAct3();
        await _npcUse(Npc.garen);
        _notify();
        return AllyTrainResult(
            id: id, name: b.name, levelUp: b.level > a.level, stat: stat, statPlus: plusN, skill: skill);
      });

  // ───────────── ④ 시련 (매주 월요일 새로 · 하루 1번)

  /// 시련을 시작한다 (시작하면 오늘 몫을 쓴다). 물약을 쓸 수 있다
  Future<Battle?> startTrial() => _serial(() async {
        if (!trainingOpen || trialDoneToday) return null;
        var t = _training;
        if (t.trialWeek != _trainingWeek) {
          t = t.copyWith(trialWeek: _trainingWeek, trialBest: 0, trialMarks: const []);
        }
        await _saveTraining(t.copyWith(trialDay: _today));
        return _trainingBattle(TrainingRules.trialFoes(player.level.level),
            potions: true);
      });

  /// 시련이 끝났을 때: 이번 주 최고 · 처음 넘긴 5·10·15판 보상 · 처음 15판 칭호
  Future<TrialResult> finishTrial(Battle b) => _serial(() async {
        await _consumeBattlePotions(b);
        final n = b.purified.length;
        var t = _training;
        if (t.trialWeek != _trainingWeek) {
          t = t.copyWith(trialWeek: _trainingWeek, trialBest: 0, trialMarks: const []);
        }
        final marks = [
          for (final m in trialMarks)
            if (n >= m && !t.trialMarks.contains(m)) m,
        ];
        final gifts = <String, int>{};
        for (final m in marks) {
          TrainingRules.trialReward(m).forEach((k, v) => gifts[k] = (gifts[k] ?? 0) + v);
        }
        final title = n >= TrainingRules.trialTitleAt && t.trialEver < TrainingRules.trialTitleAt;
        final newBest = n > t.trialBest;
        await _saveTraining(t.copyWith(
          trialBest: math.max(t.trialBest, n),
          trialMarks: [...t.trialMarks, ...marks],
          trialEver: math.max(t.trialEver, n),
        ));
        final got = gifts.isEmpty ? <String>[] : await _applyGifts(gifts);
        if (title) {
          final today = await _todayRecord();
          await _save(today.copyWith(
              counters: DailyRecord.addCounts(today.counters, {TitleRules.trialCounter: 1})));
        }
        if (n >= 10) await _npcTally(NpcTally.trial10);
        // 가렌 — 시련 기록을 넘었을 때
        if (newBest && n > 0) await _smallTrigger(Npc.garen);
        await _npcUse(Npc.garen);
        _notify();
        return TrialResult(
          floors: n,
          best: math.max(t.trialBest, n),
          newBest: newBest && n > 0,
          marks: marks,
          got: got,
          title: title,
        );
      });

  // ───────────── 저장

  Future<void> _saveTraining(TrainingState s) async {
    _training = s;
    await _saveJson(AppController._trainingKey, s.toJson());
    _notify();
  }
}
