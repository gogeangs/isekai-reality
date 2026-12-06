part of '../app_controller.dart';

extension JobBattleOps on AppController {
  /// 전투 칸에 끼울 수 있는 것: 'job:<스킬>' (주·보조 직업 전투 스킬) · 'mastery:<숙련도>'
  List<String> get loadoutChoices => [
        for (final (s, _) in jobSkills)
          if (JobRules.skill(s).isBattle) 'job:${s.name}',
        for (final m in Mastery.values)
          if (masteryStage(m).index >= MasteryStage.expert.index)
            'mastery:${m.name}',
      ];

  /// 전투 칸 2개 (아직 고른 적이 없으면 저절로 채운 값)
  List<String> get battleLoadout {
    final ok = loadoutChoices;
    if (_jobs.loadout.isEmpty) return ok.take(2).toList();
    final set = ok.toSet();
    if (fourSlots) {
      // 묶음 85 #420: 칸 자리를 지킴 (빈 칸 '') · 강타 · 방어 태세도 넣을 수 있음
      set.addAll(const [baseBash, baseStance]);
      return [for (var i = 0; i < 2; i++) i < _jobs.loadout.length && set.contains(_jobs.loadout[i]) ? _jobs.loadout[i] : ''];
    }
    return [
      for (final x in _jobs.loadout)
        if (set.contains(x)) x,
    ].take(2).toList();
  }

  // ───────────── 묶음 85 #420: 각성 뒤 칸 4개 (칸 1 · 2 + 강타 · 방어 태세 자리였던 칸 3 · 4) + 펫

  static const String baseBash = 'base:bash';
  static const String baseStance = 'base:stance';

  /// 각성 뒤에만 칸 4개
  bool get fourSlots => _jobs.awakened;

  /// 칸 3 · 4 ('' = 비어 있음)
  List<String> get battleExtra {
    if (!fourSlots) return const [];
    if (_jobs.extra.isEmpty) return const [baseBash, baseStance];
    final ok = {...loadoutChoices, baseBash, baseStance};
    return [for (var i = 0; i < 2; i++) i < _jobs.extra.length && ok.contains(_jobs.extra[i]) ? _jobs.extra[i] : ''];
  }

  /// 칸 1~4 (각성 뒤 · 빈 칸은 '')
  List<String> get battleSlots {
    final a = battleLoadout;
    return [a.isNotEmpty ? a[0] : '', a.length > 1 ? a[1] : '', ...battleExtra];
  }

  /// 전투 화면 버튼 줄 (각성 뒤): 칸 3 · 칸 4 (예전 강타 · 방어 태세 자리) · 칸 1 · 칸 2. 각성 전 null
  List<String>? get battleBar {
    if (!fourSlots) return null;
    final s = battleSlots;
    return [s[2], s[3], s[0], s[1]];
  }

  /// 전투 화면(실시간)의 직업 스킬 — 각성 뒤엔 칸 4개 모두
  List<(JobSkill, int, double)> get battleBarJobSlots => [
        for (final e in fourSlots ? battleSlots : battleLoadout)
          if (e.startsWith('job:'))
            if (JobRules.parseSkill(e.substring(4)) case final s?)
              (s, skillCost(s), skillPower(s) * jobStatRatio(s)),
      ];

  /// 전투 화면의 직업 스킬 칸: (스킬, MP, 단계 세기)
  List<(JobSkill, int, double)> get battleJobSlots => [
        for (final e in battleLoadout)
          if (e.startsWith('job:'))
            if (JobRules.parseSkill(e.substring(4)) case final s?)
              (s, skillCost(s), skillPower(s) * jobStatRatio(s)),
      ];

  /// 묶음 76 #341: 이 스킬 직업의 주 스탯 바탕 / 힘 바탕 (장비 · 버프 스탯 더한 값).
  /// 보조 직업 스킬은 보조 직업의 주 스탯 — 스킬이 속한 직업으로 정해진다
  double jobStatRatio(JobSkill s) => JobRules.statRatio(
      // 묶음 77 #341: 숨은 이명 전용 스킬은 주 직업의 주 스탯
      JobRules.mainStat(
          (activePair?.skill == s || JobRules.isCommon(s)) && mainJob != null ? mainJob! : JobRules.jobOf(s)),
      level: player.level.level,
      stats: combatStats + gear.stats);

  /// 지금 주 직업의 주 스탯 (없으면 null)
  StatKind? get mainJobStat => mainJob == null ? null : JobRules.mainStat(mainJob!);

  /// 숙련 스킬을 썼을 때: 장사·의뢰(동전 튕기기)는 금화가 조금 든다
  Future<void> payMasterySkill(Mastery m) async {
    if (m != Mastery.trade) return;
    final t = await _todayRecord();
    final g = math.min(player.gold, 5);
    if (g <= 0) return;
    await _save(
        t.copyWith(spends: DailyRecord.addCounts(t.spends, {Wallet.gold: g})));
  }

  /// 스킬 페이지에서 칸 [i] 에 [entry] 를 끼운다 (null 이면 비움)
  Future<void> setLoadout(int i, String? entry) async {
    if (fourSlots) {
      // 묶음 85 #420: 칸 4개 — 같은 스킬은 두 칸에 못 넣음 (이미 있으면 서로 바꿈)
      final all = [...battleSlots];
      if (entry != null) {
        final other = all.indexOf(entry);
        if (other >= 0 && other != i) all[other] = all[i];
      }
      all[i] = entry ?? '';
      await _saveJobs(_jobs.copyWith(loadout: all.sublist(0, 2), extra: all.sublist(2, 4)));
      return;
    }
    final cur = [...battleLoadout];
    while (cur.length < 2) {
      cur.add('');
    }
    if (entry != null) {
      final other = cur.indexOf(entry);
      if (other >= 0 && other != i) cur[other] = cur[i];
    }
    cur[i] = entry ?? '';
    await _saveJobs(_jobs.copyWith(loadout: cur));
  }

  /// 새로 얻은 전투 스킬 [entry] 를 빈 칸에 (고른 적이 없으면 저절로 채워짐)
  Future<void> _fillLoadout([String? entry]) async {
    if (entry == null || _jobs.loadout.isEmpty) return;
    if (fourSlots) {
      final all = [...battleSlots];
      final at = all.indexOf('');
      if (all.contains(entry) || at < 0) return;
      all[at] = entry;
      await _saveJobs(_jobs.copyWith(loadout: all.sublist(0, 2), extra: all.sublist(2, 4)));
      return;
    }
    final cur = [...battleLoadout];
    if (cur.contains(entry) || cur.length >= 2) return;
    cur.add(entry);
    await _saveJobs(_jobs.copyWith(loadout: cur));
  }

  // ───────────── 스킬 페이지 열기 (#198) · 숙련 스킬 (#197)

  /// 스킬 페이지가 열렸는지 (첫 「숙련된」 또는 Lv.15 각성 중 먼저)
  bool get skillPageOpen => _jobs.pageOpen;

  /// 「새로 열렸어요」 카드·손가락 안내를 보여 줄 때인지
  bool get skillIntroPending =>
      _tourHold.contains('skill') ||
      _jobs.pageOpen &&
      !_jobs.pageIntro &&
      !inTutorial &&
      pendingLevelUp == null &&
      !farewellPending &&
      !jobAwakenPending;

  Future<void> markSkillIntro() async {
    endTour('skill');
    if (_jobs.pageIntro) return;
    await _saveJobs(_jobs.copyWith(pageIntro: true));
  }


  /// 스킬 페이지가 열리는지 · 숙련 스킬을 새로 익혔는지 살핀다 (단계가 오를 때)
  Future<void> _checkSkillPage({bool quiet = false}) async {
    if (!_masteryReady || !_jobs.v31) return;
    final stages = {for (final m in Mastery.values) m.name: masteryStage(m).index};
    final open = _jobs.pageOpen ||
        _jobs.awakened ||
        stages.values.any((v) => v >= MasteryStage.expert.index);
    final notes = [..._jobs.newJobs];
    final before = {..._jobs.masteryShown};
    var changed = open != _jobs.pageOpen;
    if (open) {
      final fresh = <String>[];
      for (final m in Mastery.values) {
        final was = _jobs.masteryShown[m.name] ?? 0;
        final st = stages[m.name]!;
        for (var i = was + 1; i <= st; i++) {
          fresh.add(JobRules.masterySkill(m, MasteryStage.values[i]).name);
        }
      }
      if (fresh.isNotEmpty) {
        changed = true;
        // 처음 열릴 때·예전 기록은 하나로 모아서
        if (!_jobs.pageOpen || quiet || fresh.length > 1) {
          notes.add('ms:${fresh.length}:${fresh.first}');
        } else {
          notes.add('ms:1:${fresh.first}');
        }
      }
    }
    if (!changed) return;
    await _saveJobs(_jobs.copyWith(
      pageOpen: open,
      masteryShown: open ? stages : _jobs.masteryShown,
      newJobs: notes,
    ));
    if (open && _jobs.loadout.isNotEmpty) {
      for (final m in Mastery.values) {
        final was = MasteryStage.values[
            math.min(MasteryStage.values.length - 1, before[m.name] ?? 0)];
        if (was.index < MasteryStage.expert.index &&
            stages[m.name]! >= MasteryStage.expert.index) {
          await _fillLoadout('mastery:${m.name}');
        }
      }
    }
  }

  /// 묶음 31 처음 열 때: 이미 각성한 계정은 쓰던 스킬을 Lv.1로 그대로(포인트 없이) +
  /// 각 직업 ①. 빠지는 스킬을 써 둔 게 있으면 MP를 돌려준다
  Future<void> _migrateSkills31() async {
    if (_jobs.v31) return;
    var j = _jobs;
    if (j.awakened) {
      final free = <String>{};
      for (final job in [j.mainJob, ...j.subJobs]) {
        if (job == null) continue;
        final old = _oldFirstSkill(job);
        final now = old == null ? null : JobRules.legacySkill(old);
        if (now != null && JobRules.firstOf(job) != now) free.add(now.name);
      }
      var refund = 0;
      final pending = <String>[];
      for (final p in j.pending) {
        if (JobRules.parseSkill(p) == null) {
          refund += 20;
        } else {
          pending.add(p);
        }
      }
      j = j.copyWith(
        learned: {
          for (final job in j.ownedJobs) JobRules.firstOf(job).name: 1,
          for (final f in free) f: 1,
        },
        free: free.toList(),
        pending: pending,
        mp: refund > 0 ? math.min(jobMpMax, (j.mp ?? jobMpMax) + refund) : null,
      );
    }
    _jobs = j.copyWith(v31: true);
    await _saveJobs(_jobs);
    await _checkSkillPage(quiet: true);
  }

  /// 묶음 30 에서 직업마다 쓰던 스킬 이름
  String? _oldFirstSkill(JobId j) => const {
        JobId.blacksmith: 'focusForge',
        JobId.herbalist: 'bountyTouch',
        JobId.alchemist: 'quickBrew',
        JobId.warrior: 'powerStrike',
        JobId.tamer: 'cheer',
        JobId.merchant: 'bargain',
        JobId.adventurer: 'negotiate',
        JobId.nightWalker: 'moonWalk',
        JobId.gateHeir: 'lightResonance',
        JobId.ashHunter: 'ashPurge',
        JobId.allCrafter: 'artisanIntuition',
      }[j];

  // ───────────── 고유 기술·스킬이 쓰이는 곳 (숨은 규칙)

  /// 지도에 채집 자리를 보여 주는 거리 (채집가)
  double get harvestMapRadius {
    var r = HarvestRules.mapRadiusM *
        (1 + JobRules.herbalistSight * jobTrait(JobId.herbalist));
    return r;
  }

  /// 수식어(희귀) 몬스터가 붙는 몫 (행운)
  double get modLuckBonus => StatRules.modifierBonus(combatStats);

  /// 먼 눈: 이 몬스터를 지도에 눈에 띄게 (희귀·전설 수식어)
  bool spotsSpecial(FieldSpawn s) =>
      // 묶음 57 마력 감지: 속성을 띤 몬스터
      skillTimedOn(JobSkill.manaSense) && Monsters.info(s.monster).element != null;

  /// 전투 피해 배율 (무기 장인·마수 기사·밤의 산책자)
  double get jobPower {
    if (!_jobs.awakened) return 1;
    var p = 1.0;
    final weapon = _armory.wornIn(EquipSlot.weapon);
    if (weapon != null) {
      // 묶음 31: 무기 장인 → 강화한 무기일수록 더 셈
      p *= 1 +
          JobRules.weaponsmithPerLevel *
              weapon.enhance *
              pairTrait('weaponsmith');
    }
    if (companionPet != null) {
      p *= 1 + JobRules.beastKnightDamage * pairTrait('beastKnight');
    }
    if (JobRules.isNight(_clock())) {
      p *= 1 + JobRules.nightDamage * jobTrait(JobId.nightWalker);
    }
    return p;
  }

  /// 전투에 직업 효과를 붙인다 (전사·잿빛 사냥꾼·치유사)
  Battle _withJob(Battle b) {
    // 묶음 45 #232: 세라의 방패 문장 → 보스 큰 공격 막기가 조금 쉬워짐
    if (hasRelic(Npc.sera)) b.guardEase = NpcSmallRules.crestGuard;
    // 묶음 86 #425: 공용 스킬 단계 · 튼튼한 몸 (최대 HP)
    for (final c in commonSkills) {
      b.commonLevels[c] = skillLevel(c);
    }
    // 묶음 97 #488: 마음 다잡기 — 싸움을 시작할 때 MP 조금
    final calm = commonLevel(JobSkill.bookCalmMind);
    if (calm > 0 && mp < mpMax) {
      _vitals = _vitals.copyWith(mp: math.min(mpMax, mp + math.max(1, (mpMax * JobRules.calmMindMp(calm)).round())));
      unawaited(_saveVitals());
    }
    // 묶음 31 #198: 전투 칸에 낀 숙련 스킬 (스킬 페이지가 열린 뒤)
    if (_jobs.pageOpen) {
      for (final e in fourSlots ? battleSlots : battleLoadout) {
        if (e.startsWith('mastery:')) {
          final m = Mastery.values.where((x) => 'mastery:${x.name}' == e);
          b.masteryActives.addAll(m);
        }
      }
    }
    // 묶음 57 #244: 이그니스(드래곤)와 함께면 시작할 때 불 한 번
    if (_heroWith(PetSpecies.dragon)) b.openingFire = PetRules.dragonOpening;
    // 묶음 58: 3막 이름 있는 장비 (숨김) — 모모의 화관 · 아르벨의 단검 · 루시의 빛꽃 · 왕의 망토
    bool worn(EquipBase x) => _armory.items.any((i) => i.base == x && _armory.isWorn(i));
    if (worn(EquipBase.uniqMomoWreath)) {
      b.regenChance = RegionRules.momoWreathRegen;
      b.regenRatio = RegionRules.momoWreathRatio;
    }
    if (worn(EquipBase.uniqArbelDagger)) b.boundBoost = RegionRules.arbelBound;
    if (worn(EquipBase.uniqLucyFlower)) b.allyRegenChance = RegionRules.lucyFlowerAllyRegen;
    if (worn(EquipBase.uniqKingCloak)) b.potionShare = RegionRules.kingCloakPotion;
    // 묶음 59 「등불 수호단」 6개: 가끔 등불 빛 (숨김)
    b.lanternBurst = gear.sets.lanternBurst;
    b.lanternBurstMult = GuildRules.set6BurstMult;
    if (!_jobs.awakened) return b;
    // 묶음 82 #392: 자동 마시기 MP 기준 (직업 MP는 앱이 가짐)
    b
      ..autoMp = _alc.autoMp
      ..jobMpMax = jobMpMax
      ..jobMpNow = (() => jobMp)
      ..onJobMp = ((g) => unawaited(_setJobMp(math.min(jobMpMax, jobMp + g))))
      ..onAutoMpChanged = ((v) => unawaited(setAutoUse(mpPercent: v)));
    b.weaponEnhance = _armory.wornIn(EquipSlot.weapon)?.enhance ?? 0;
    b.artisanSubs = subJobs.length;
    b.nightTime = JobRules.isNight(_clock());
    b.lowHpBoost = JobRules.warriorLowHp * jobTrait(JobId.warrior);
    b.ashBoost = JobRules.ashDamage * jobTrait(JobId.ashHunter);
    b.healBoost = JobRules.healerHeal * jobTrait(JobId.priest);
    _withJob57(b);
    return b;
  }

  /// 묶음 57 #249: 새 전투 직업 고유 기술 · 보조 각인 · 특별 짝 · 잘 맞는 무기 (숨은 규칙)
  void _withJob57(Battle b) {
    final w = jobTrait(JobId.warrior);
    if (w > 0) {
      b.bashBoost = JobPairRules.warriorBash * w;
      b.bashFast = w >= 1;
    }
    b.extraEvade += JobPairRules.rogueDodge * jobTrait(JobId.rogue);
    final k = jobTrait(JobId.knight);
    if (k > 0) {
      b.takenMult *= 1 - JobPairRules.knightGuard * k;
      b.guardEase *= 1 + JobPairRules.knightBlock * k;
    }
    if (preferredWeaponOn) b.dealMult *= 1 + JobPairRules.preferredWeapon;
    // 보조 각인 (전투 주일 때 싸움에 붙음)
    double im(JobId j) => imprintOf(j, combat: true);
    if (im(JobId.warrior) > 0) b.lowHpBoost += 0.10 * im(JobId.warrior);
    if (im(JobId.archer) > 0) b.firstStrike = true;
    if (im(JobId.mage) > 0 && b.attackElement == null) b.dealMult *= 1 + 0.05 * im(JobId.mage);
    if (im(JobId.priest) > 0) b.lifeSteal += 0.05 * im(JobId.priest);
    if (im(JobId.rogue) > 0) {
      b.doubleHit += 0.12 * im(JobId.rogue);
      if (_random.nextDouble() < 0.25 * im(JobId.rogue)) b.extraLoot = true;
    }
    if (im(JobId.knight) > 0) {
      b.takenMult *= 1 - 0.06 * im(JobId.knight);
      b.guardEase *= 1 + 0.10 * im(JobId.knight);
    }
    if (im(JobId.blacksmith) > 0) b.dealMult *= 1 + 0.01 * b.weaponEnhance * im(JobId.blacksmith);
    if (im(JobId.alchemist) > 0) {
      b.skillDot = true;
      b.healBoost += 0.10 * im(JobId.alchemist);
    }
    if (im(JobId.herbalist) > 0) b.bindChance = 0.06 * im(JobId.herbalist);
    if (im(JobId.merchant) > 0) b.goldBonus = true;
    if (im(JobId.tamer) > 0) b.petAssist = 0.20 * im(JobId.tamer);
    if (im(JobId.nightWalker) > 0 && b.nightTime) b.dealMult *= 1 + 0.08 * im(JobId.nightWalker);
    if (im(JobId.gateHeir) > 0) b.ashBoost += 0.08 * im(JobId.gateHeir);
    if (im(JobId.ashHunter) > 0) b.ashBoost += 0.10 * im(JobId.ashHunter);
    if (im(JobId.allCrafter) > 0) b.dealMult *= 1 + 0.04 * im(JobId.allCrafter);
    if (im(JobId.adventurer) > 0 && b.foe.isBoss) b.dealMult *= 1 + 0.06 * im(JobId.adventurer);
    // 숨은 특별 짝 (새로 생긴 셋)
    switch (activePair?.id) {
      case 'paladin':
        b.paladin = true;
      case 'nightThief':
        b.nightThief = true;
        if (b.nightTime) b.extraLoot = true;
      case 'spellblade':
        b.spellblade = true;
      default:
        break;
    }
  }

  /// 의뢰 금화 (수완: 이번 의뢰 두 배)
  Future<int> _knackGold(int gold) async {
    if (gold <= 0) return gold;
    return await _consumeSkill(JobSkill.knack) ? gold * 2 : gold;
  }

  /// 판 금화 (행상인·물약 상인·대흥정·특가 판매)
  Future<int> _jobSellGold(int gold, {bool potion = false}) async {
    if (!_jobs.awakened || gold <= 0) return gold;
    var g = gold.toDouble();
    if (potion) {
      g *= 1 + JobRules.potionMerchantGold * pairTrait('potionMerchant');
      if (await _consumeSkill(JobSkill.specialSale)) g *= JobRules.specialSale;
    }
    if (await _consumeSkill(JobSkill.bargain)) g *= 1 + JobRules.bargain;
    return g.round();
  }

  /// 산 값에서 돌려받는 금화 (물약 상인 물약 도매 · 대흥정)
  Future<int> _jobBuyRefund(int price, {bool potion = false}) async {
    if (!_jobs.awakened || price <= 0) return 0;
    var cut = 0.0;
    // 묶음 87 #435: 공용 「흥정」은 값 자체를 깎아 보여 줌 (shopPrice) — 여기서는 안 셈
    if (potion) {
      cut += JobRules.potionWholesale * pairTrait('potionMerchant');
    }
    if (await _consumeSkill(JobSkill.bargain)) {
      cut += JobRules.bargain * skillPower(JobSkill.bargain);
    }
    return (price * math.min(0.6, cut)).round();
  }

  /// 오늘 붙는 네 번째 의뢰 (상인 발 넓은 상인) 표시를 오늘 기록에 남긴다
  Future<void> _jobQuests() async {
    if (!_jobs.awakened || _history.isEmpty) return;
    final today = _history.last;
    if (today.dayKey != DailyRecord.dayKeyOf(_clock())) return;
    final want =
        (JobRules.merchantQuests * jobTrait(JobId.merchant)).round() > 0;
    final has = (today.counters[QuestRules.quest4Key] ?? 0) > 0;
    if (!want || has) return;
    final r = today.copyWith(
        counters: {...today.counters, QuestRules.quest4Key: 1});
    await _save(r.copyWith(questsCompleted: QuestRules.completedCount(r)));
  }

  /// 잡화상 거래 1번 (네 번째 의뢰)
  Future<void> _shopTraded() async {
    final t = await _todayRecord();
    final r = t.copyWith(
        counters: DailyRecord.addCounts(t.counters, {QuestRules.shopTradeKey: 1}));
    await _save(r.copyWith(questsCompleted: QuestRules.completedCount(r)));
  }

  /// 방금 순례자가 작은 선물을 찾았는지 (한 번 알려 주고 false)
  bool takeJobFind() {
    final v = _jobFind;
    _jobFind = false;
    return v;
  }
}
