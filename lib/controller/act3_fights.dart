part of '../app_controller.dart';

extension Act3FightOps on AppController {
  /// 싸움 하나를 시작한다 (여정 기력을 쓰는 싸움이면 먼저 씀). 못 하면 null
  Battle? startEncounter(A3Enc e) {
    if (!act3Open || hp <= 0 || _act3.energy < e.energy) return null;
    final lv = player.level.level;
    final reg = RegionRules.byPlace(e.place ?? '');
    final floors = [for (final m in e.foes) _a3Foe(m, e.kind, lv, reg)];
    if (e.energy > 0) {
      _act3 = _act3.copyWith(energy: _act3.energy - e.energy);
      unawaited(_saveAct3());
    }
    _a3Enc = e;
    _stopResting();
    // 3막 지역(속성) 싸움 · 보스 · 요새 층은 속성 공격이 더 아픔
    return _withEdge(
        e.kind.boss || e.kind == A3Kind.floor ? AlchemyRules.edgeBoss : AlchemyRules.edgeRegion, _a3Battle(floors));
  }

  /// 등불 보스는 턴제 (말풍선 예고 · 동료 스킬 · 보스마다 특별 규칙)
  bool isLampTurn(A3Enc e) => e.kind == A3Kind.lamp && e.foes.isNotEmpty && LampTurnRules.of(e.foes.first) != null;

  LampTurn? startLampTurn(A3Enc e) {
    final boss = e.foes.isEmpty ? null : LampTurnRules.of(e.foes.first);
    if (boss == null || !act3Open || hp <= 0 || _act3.energy < e.energy) return null;
    final reg = RegionRules.byPlace(e.place ?? '');
    final region = reg?.region.index ?? 0;
    if (e.energy > 0) {
      _act3 = _act3.copyWith(energy: _act3.energy - e.energy);
    }
    final key = 'lampTurn:${boss.name}';
    final first = !_act3.has(key);
    if (first) _act3 = _act3.flag(key);
    unawaited(_saveAct3());
    _a3Enc = e;
    _stopResting();
    final lv = player.level.level;
    final b = _a3Battle([_a3Foe(e.foes.first, e.kind, lv, reg)]);
    final pet = companionPet;
    return LampTurn(
      boss: boss,
      level: Act3Rules.foeLevel(lv, Act3Rules.regions[region].level),
      region: region,
      heroMaxHp: b.playerMaxHp,
      heroHp: b.playerHp,
      heroAttack: b.playerAttack,
      crit: b.playerCrit,
      evade: b.playerEvade,
      damageTaken: b.damageTaken,
      dealMult: b.dealMult,
      mp: _jobs.awakened ? jobMp : 0,
      mpMax: _jobs.awakened ? jobMpMax : 0,
      skills: [
        if (_jobs.awakened)
          for (final (sk, cost, power) in battleJobSlots.take(2))
            AshTurnSkill(
                key: sk.name, name: JobRules.skill(sk).name, mp: cost, attack: JobRules.skill(sk).attack, power: power),
      ],
      allies: [
        for (final a in fightAllies.take(2))
          if (battleAlly(a) case final x)
            LampAlly(
              name: x.name,
              story: a.story,
              maxHp: x.maxHp,
              attack: x.attack,
              skill: x.skill,
              crit: x.crit,
              every: math.max(2, (x.chargeTicks / 2.3).round()),
              light: x.element == Element.light || a.story == StoryAlly.teo.name,
              priest: !a.isStory && a.job == AllyJob.priest.name,
            ),
      ],
      hasPet: pet != null,
      petAdult: pet?.adult ?? false,
      potions: [
        for (final p in battlePotions)
          if (p.hpRatio > 0) p
      ],
      hints: first,
      rng: _random,
    );
  }

  /// 등불 보스 턴제가 끝났을 때 (이기면 보통 싸움과 같은 보상 · 지면 그 지역 마을로)
  Future<Act3FightResult> finishLampTurn(LampTurn t) => _serial(() async {
        final e = _a3Enc ?? A3Enc(kind: A3Kind.lamp, foes: [LampTurnRules.monster(t.boss)]);
        _a3Enc = null;
        if (!t.isOver) return const Act3FightResult(won: false);
        await _consumePotionKeys(t.potionsUsed);
        _vitals = _vitals.copyWith(hp: t.hp, lastMaxHp: maxHp);
        await _saveVitals();
        if (_jobs.awakened) await _setJobMp(t.mp);
        await _spendBattleBuffs();
        // 함께 싸운 동료(둘) 장비가 닳음
        // 내 장비도 닳음 (보스 2 · 지면 +2는 아래 _defeated) · 동료 둘은 그 절반
        await _wear(Act3Rules.fightWear(true));
        await _wearAllies(Act3Rules.fightWear(true) + (t.won ? 0 : RuleConstants.defeatExtraWear), take: 2);
        if (!t.won) {
          await _defeated();
          _notify();
          return const Act3FightResult(won: false);
        }
        return _a3Win(e, count: 1, extraLoot: t.extraLoot, first: e.foes.first);
      });

  /// 3막 전투 하나 (내 능력 · 장비 · 펫 · 동료 · 이름 있는 장비)
  Battle _a3Battle(List<Foe> floors) {
    final p0 = player;
    return _withUnicorn(_withJob(Battle.forPlayer(
      level: p0.level.level,
      stats: combatStats,
      floors: floors,
      rng: _random,
      startHp: hp,
      skillChargeTicks: _skillTicks(p0),
      gear: gear,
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
      allies: [for (final a in fightAllies) battleAlly(a)],
    )));
  }

  /// 루체(유니콘)와 함께면 3막에서 져도 한 번 그 자리에서 다시 일어남
  Battle _withUnicorn(Battle b) {
    if (_heroWith(PetSpecies.unicorn)) b.revives += 1;
    // 지역 2~5 이름 있는 장비 (숨김)
    bool worn(EquipBase x) => _armory.items.any((i) => i.base == x && _armory.isWorn(i));
    if (worn(EquipBase.uniqPhoenixCharm)) b.revives += RegionRules.phoenixCharmRevive;
    final h = _clock().hour;
    if (worn(EquipBase.uniqMoonFang) && (h >= 19 || h < 6)) b.dealMult *= 1 + RegionRules.moonFangNight;
    final w = _armory.wornIn(EquipSlot.weapon);
    if (w?.base == EquipBase.uniqGrumHammer) {
      b.dealMult *= 1 + RegionRules.grumHammerPerLevel * w!.enhance;
    }
    return b;
  }

  Foe _a3Foe(MonsterId m, A3Kind k, int lv, [RegionContent? reg]) {
    final (hpX, atkX) = switch (k) {
      A3Kind.mid => (BaldrinRules.midHp, BaldrinRules.midAtk),
      A3Kind.den => (BaldrinRules.denHp, BaldrinRules.denAtk),
      // 등불 보스(다섯 모두 턴제)는 LampTurnRules 값으로 싸움 — 여기 Foe 는 주인공 숫자를 읽는 데만 씀 (#582)
      _ => (Act3Rules.fieldHp, Act3Rules.fieldAttack),
    };
    // 지역 2~5는 그 지역 레벨 · 지역마다 조금 더 · 심층은 층마다 더
    final regionLv = reg == null ? Act3Rules.openLevel : Act3Rules.region(reg.region).level;
    final b = BattleRules.fieldFoe(level: Act3Rules.foeLevel(lv, regionLv), monster: m);
    var scale = reg == null ? 1.0 : RegionRules.hpScale(reg.region);
    final deep = reg != null && regionFloorNow(reg) > reg.floors.length && (k == A3Kind.floor || k == A3Kind.mid);
    if (deep) scale *= RegionRules.deepScale(regionFloorNow(reg));
    // 요새 층 · 중간 보스 · 숨은 보스 (심층은 그대로)
    final ri = reg?.region.index ?? 0;
    final tune = deep
        ? 1.0
        : switch (k) {
            A3Kind.floor => Act3Rules.floorTune[ri],
            A3Kind.mid => Act3Rules.midTune[ri],
            A3Kind.den => Act3Rules.hiddenTune[ri],
            _ => 1.0,
          };
    // 지역마다 +5% (필드 · 요새 층 · 등불 · 중간 · 숨은 보스 모두) (#521)
    final power = Act3Rules.regionPower(ri);
    return Foe(
      monster: m,
      maxHp: math.max(1, (b.maxHp * hpX * scale * tune * power).round()),
      attack: math.max(1, (b.attack * atkX * (1 + (scale - 1) / 2) * tune * power).round()),
      defense: b.defense,
      speed: b.speed,
    );
  }

  /// 장비 하나를 굴려 가방(넘치면 우편)으로
  Future<EquipItem> _a3Gear(EquipBase base, {bool rare = false, Element? element, MonsterId? monster}) async {
    final grade = EquipmentRules.rollGrade(_random, rare: rare);
    final a = _armory;
    final item = EquipItem(
      uid: 'eq${a.nextId}',
      base: base,
      grade: grade,
      // 3막 장비는 3막 표 · 그 몬스터가 잘 주는 능력
      extras: EquipmentRules.rollExtras(grade, _random, act: 3, monster: monster),
      extraAct: 3,
      extraMon: monster?.name,
      element: element ?? (base == EquipBase.baldrinWeapon ? Element.light : null),
    );
    await _saveArmory(a.copyWith(nextId: a.nextId + 1));
    await _giveEquipOrMail(item, title: '저쪽 세계 전리품');
    if (BaldrinRules.uniques.contains(base) || RegionRules.all.any((r) => r.uniques.contains(base))) {
      _act3 = _act3.copyWith(found: {..._act3.found, base.name});
    }
    return item;
  }

  Future<EquipItem> _a3Normal([RegionContent? r, MonsterId? monster]) {
    final pool = r?.gear ?? Act3Rules.baldrinGear;
    return _a3Gear(pool[_random.nextInt(pool.length)], element: r?.weaponElement, monster: monster);
  }

  /// 이름 있는 장비 하나 (아직 없는 것 먼저)
  Future<EquipItem> _a3Unique(List<EquipBase> from) {
    final fresh = [
      for (final b in from)
        if (!_act3.found.contains(b.name)) b
    ];
    final pool = fresh.isEmpty ? from : fresh;
    final base = pool[_random.nextInt(pool.length)];
    return _a3Gear(base, rare: true, element: base == EquipBase.uniqTeoSpear ? Element.light : null);
  }

  /// 싸움이 끝났을 때: 이기면 경험치 · 금화 · 장비 · 동료 경험치 · 퀘스트 진행.
  /// 지면 얻은 것은 그대로, 그 지역 마을로 돌아감(화면) · 여정 기력만 쓴 만큼
  Future<Act3FightResult> finishAct3Fight(Battle battle) => _serial(() async {
        final e = _a3Enc ?? const A3Enc(kind: A3Kind.field, foes: []);
        _a3Enc = null;
        if (!battle.isOver) return const Act3FightResult(won: false);
        await keepBattleHp(battle);
        await _spendBattleBuffs();
        // 함께 싸운 동료 장비가 닳음 (지면 더)
        // 내 장비도 같은 표로 (지면 +2는 아래 _defeated에서 한 번만) · 동료는 그 절반
        final wear = Act3Rules.fightWear(e.kind.boss || e.kind == A3Kind.floor);
        await _wear(wear);
        await _wearAllies(wear + (battle.phase != BattlePhase.cleared ? RuleConstants.defeatExtraWear : 0));
        if (battle.phase != BattlePhase.cleared) {
          _cartAmbush = null; // 호위 싸움에서 지면 보상 없음
          if (e.kind == A3Kind.escort) await dropEscortAmbush(); // #580 그 몫만 없음
          await _defeated();
          _notify();
          return const Act3FightResult(won: false);
        }
        // 보통 싸움은 넘친 것을 결과 창 팔기 / 버리기로, 보스(중간 · 등불 · 숨은)는 우편함 그대로
        Future<Act3FightResult> win() =>
            _a3Win(e, count: battle.floors.length, extraLoot: battle.extraLoot, first: battle.floors.first.monster);
        return e.kind.boss ? win() : _battleLoot(win);
      });

  /// 이긴 뒤: 경험치 · 금화 · 장비 · 동료 경험치 · 퀘스트 진행 (실시간 · 턴제 같이)
  Future<Act3FightResult> _a3Win(A3Enc e,
      {required int count, required bool extraLoot, required MonsterId first}) async {
    final reg = RegionRules.byPlace(e.place ?? '');
    final boss = e.kind == A3Kind.mid || e.kind == A3Kind.lamp || e.kind == A3Kind.den;
    final exp0 = switch (e.kind) {
      A3Kind.mid => RuleConstants.fieldMonsterExp * BaldrinRules.midExp,
      A3Kind.lamp => RuleConstants.fieldMonsterExp * BaldrinRules.lampExp,
      A3Kind.den => RuleConstants.fieldMonsterExp * BaldrinRules.denExp,
      _ => Act3Rules.fieldExp * count,
    };
    // 잡는 순간의 레벨만큼 (숨김) · 3막은 기본값 약 40% 낮게
    // 경험치도 지역 배율 (금화는 아님)
    final exp = (exp0 *
            Act3Rules.expCut *
            Act3Rules.regionPower(reg?.region.index ?? 0) *
            WalkRewardRules.huntMult(player.level.level) *
            (1 + gear.exOf(ExtraRules.exp)))
        .round();
    var gold = boss
        ? BaldrinRules.bossGoldMin + _random.nextInt(BaldrinRules.bossGoldMax - BaldrinRules.bossGoldMin + 1)
        : Act3Rules.fieldGoldMin + _random.nextInt(Act3Rules.fieldGoldMax - Act3Rules.fieldGoldMin + 1);
    // 흑등 상회의 빛 등불 — 이기면 금화 조금 더 (숨김)
    if (_armory.items.any((i) => i.base == EquipBase.uniqBlackLantern && _armory.isWorn(i))) {
      gold = (gold * (1 + RegionRules.blackLanternGold)).round();
    }
    // 장비 「금화」
    gold = (gold * (1 + gear.exOf(ExtraRules.gold))).round();
    final today = await _todayRecord();
    await _save(today.copyWith(
      gains: DailyRecord.addCounts(today.gains, {'exp': exp, Wallet.gold: gold}),
      // #580 게시판 호위 습격은 3막 지역 싸움으로 세지 않음
      counters: e.kind == A3Kind.escort
          ? null
          : DailyRecord.addCounts(today.counters, {'act3Fight': 1, 'a3fight:${reg?.prefix ?? 'baldrin'}': 1}),
    ));
    final items = <EquipItem>[];
    final lines = <String>[];
    var tickets = 0;
    // 장비: 보통 싸움은 가끔 하나 (훔치기면 한 번 더), 보스는 더 자주
    final gearChance = switch (e.kind) {
      A3Kind.mid => 0.6,
      A3Kind.lamp || A3Kind.den => 1.0,
      _ => Act3Rules.gearDrop,
    };
    for (var k = 0; k < (extraLoot ? 2 : 1); k++) {
      if (_random.nextDouble() < gearChance * (1 + gear.exOf(ExtraRules.drop))) items.add(await _a3Normal(reg, first));
    }
    // 이름 있는 장비 (아주 드물게, 숨은 보스는 처음 한 번 꼭)
    final firstDen = e.kind == A3Kind.den && !_act3.has(reg == null ? 'denBoss' : '${reg.prefix}:hiddenBoss');
    final uChance = reg != null
        ? switch (e.kind) {
            A3Kind.lamp => RegionRules.uniqLamp,
            A3Kind.mid => RegionRules.uniqMid,
            A3Kind.den => firstDen ? 1.0 : RegionRules.uniqHidden,
            _ => 0.0,
          }
        : switch (e.kind) {
            A3Kind.lamp => BaldrinRules.uniqLamp,
            A3Kind.mid => BaldrinRules.uniqMid,
            A3Kind.den => firstDen ? 1.0 : BaldrinRules.uniqDen,
            _ => 0.0,
          };
    if (reg != null && _random.nextDouble() < uChance) {
      items.add(await _a3Unique(reg.uniques));
    } else if (reg == null && _random.nextDouble() < uChance) {
      items.add(await _a3Unique(switch (e.kind) {
        A3Kind.den => const [EquipBase.uniqWindPendant],
        A3Kind.lamp => const [EquipBase.uniqVolkHelm, EquipBase.uniqTeoSpear],
        _ => const [EquipBase.uniqVolkHelm],
      }));
    }
    // 동료 경험치 (내 레벨을 넘지 못함)
    final ups = <String, int>{};
    var s = _act3;
    final fought = e.kind == A3Kind.escort ? [for (final a in escortAmbushAllies) a.id] : s.party;
    for (final id in fought) {
      final a = s.ally(id);
      if (a == null || (e.kind != A3Kind.escort && cartAllies.contains(id))) continue;
      // 뒤처진 동료는 배수 (보스 3배와 곱함) · 훈련으로 쌓아 둔 경험치도 이어서 씀 (#557)
      final grown = _allyGrow(
          a, Act3Rules.allyExpField * (boss ? 3 : 1) * Act3Rules.allyCatchUp(a.level, player.level.level));
      if (grown.level != a.level) ups[a.name] = grown.level;
      s = s.replaceAlly(grown);
      // 마을 사람 동료는 함께 싸우면 친해지기 점수 (하루 쓰기 한도 안)
      if (a.story == StoryAlly.lian.name) await _npcUse(Npc.lian);
      if (a.story == StoryAlly.garen.name) await _npcUse(Npc.garen);
      // 바르칸 · 포포 · 세라도 마을 사람 친해지기와 이어짐
      if (a.story == StoryAlly.barkan.name) await _npcUse(Npc.barkan);
      if (a.story == StoryAlly.popo.name) await _npcUse(Npc.popo);
      if (a.story == StoryAlly.sera.name) await _npcUse(Npc.sera);
    }
    final firstFight = !s.firstFight && first == MonsterId.goblinRaider && e.kind == A3Kind.field;
    _act3 = s.copyWith(firstFight: s.firstFight || firstFight, wins: s.wins + 1);
    // 지역 2~5
    var lampNow = false;
    if (reg != null) {
      final (t, l) = await _regionAfterWin(reg, e, lines);
      tickets += t;
      lampNow = l;
    }
    // 장소·퀘스트 진행 (발드린)
    if (reg == null) {
      switch (e.kind) {
        case A3Kind.field:
          if (e.place == 'baldrin_ashplain') _sideStep(SideQuest.beacon, lines, '봉화대에 다시 불을 붙였어요');
          if (e.place == 'baldrin_wallroad') _sideStep(SideQuest.roster, lines, '무너진 돌 틈에서 신병 이름표를 찾았어요');
          if (e.place == 'baldrin_wolfhill' && !_act3.has('fur') && _random.nextDouble() < BaldrinRules.furChance) {
            _act3 = _act3.flag('fur');
            lines.add(BaldrinRules.furLine);
          }
        case A3Kind.nest:
          _sideStep(SideQuest.child, lines, '하피 둥지에서 울고 있던 아이를 구했어요');
        case A3Kind.wall:
          _act3 = _act3.flag('wallFought');
          lines.add(BaldrinRules.letterLine);
        case A3Kind.mid:
          if (_act3.quests[SideQuest.dew.name] == 1 && !_act3.has('dew')) {
            _act3 = _act3.flag('dew');
            _sideStep(SideQuest.dew, lines, '사냥개 우리 뒤 숨은 샘에서 빛 이슬을 떠 왔어요');
          }
        case A3Kind.lamp:
          final plates = _act3.has('lamp') ? BaldrinRules.plateAgain : BaldrinRules.plateFirst;
          await _grant(0, 0, {MaterialId.hollowPlate: plates}, title: '잿빛 빈 갑주 조각');
          lines.add('빈 갑주 조각 $plates개를 얻었어요');
          if (!_act3.has('dungeon')) {
            _act3 = _act3.flag('dungeon');
            tickets += BaldrinRules.dungeonTicket;
          }
          if (!_act3.has('lamp')) {
            _act3 = _act3.flag('lamp');
            tickets += BaldrinRules.lampTickets;
            final t = await _todayRecord();
            await _save(t.copyWith(
                counters: DailyRecord.addCounts(t.counters, {TitleRules.skyCounter(TitleId.baldrinLamp): 1})));
          }
        case A3Kind.den:
          if (firstDen) {
            _act3 = _act3.flag('denBoss');
            final t = await _todayRecord();
            await _save(t.copyWith(
                counters: DailyRecord.addCounts(t.counters, {TitleRules.skyCounter(TitleId.windMemory): 1})));
          }
        case A3Kind.floor || A3Kind.event || A3Kind.escort:
          break;
      }
    }
    // 3막 등불 보스 · 숨은 보스 — 처음 쓰러뜨리면 진화의 돌 1개, 다시면 가끔
    if (e.kind == A3Kind.lamp || e.kind == A3Kind.den) {
      final k = '${e.kind == A3Kind.lamp ? 'evoLamp' : 'evoDen'}:${reg?.prefix ?? 'baldrin'}';
      final first = !_act3.has(k);
      // 등불 보스는 쓰러뜨릴 때마다 그 지역 속성 보석 (처음 3개 · 다시 1~2개)
      if (e.kind == A3Kind.lamp) {
        final gem = Materials.elementGem(PetEvoRules.lampGemElement(reg?.weaponElement));
        final n = first
            ? PetEvoRules.lampGemFirst
            : PetEvoRules.lampGemMin + _random.nextInt(PetEvoRules.lampGemMax - PetEvoRules.lampGemMin + 1);
        await _grant(0, 0, {gem: n}, title: Materials.info(gem).name);
        lines.add('${Materials.info(gem).name} $n개를 얻었어요');
      }
      // 숨은 보스는 독 보석 (처음 3개 · 다시 1~2개)
      if (e.kind == A3Kind.den) {
        final gem = Materials.elementGem(PetEvoRules.denGemElement);
        final n = first
            ? PetEvoRules.denGemFirst
            : PetEvoRules.denGemMin + _random.nextInt(PetEvoRules.denGemMax - PetEvoRules.denGemMin + 1);
        await _grant(0, 0, {gem: n}, title: Materials.info(gem).name);
        lines.add('${Materials.info(gem).name} $n개를 얻었어요');
      }
      if (first || _random.nextDouble() < PetEvoRules.lampAgain) {
        if (first) _act3 = _act3.flag(k);
        await _giveEvoStone('진화의 돌');
        lines.add('진화의 돌을 얻었어요');
      }
    }
    if (tickets > 0) _act3 = _act3.copyWith(tickets: _act3.tickets + tickets);
    // 99 이기면 「또는 걸어서」 막대를 조금 (보스는 더) · 단서 ① 중간 보스 · ② 필드 낡은 이정표
    var roadGot = 0;
    if (_roadOpen && e.kind != A3Kind.escort) {
      roadGot = switch (e.kind) {
        A3Kind.floor => Act3Rules.roadFloorWin,
        A3Kind.mid => Act3Rules.roadMidWin,
        A3Kind.den => Act3Rules.roadDenWin,
        A3Kind.lamp => Act3Rules.roadLampWin,
        _ => Act3Rules.roadFieldWin,
      };
      _addRoad(Act3Rules.srcFight, roadGot);
      if (e.kind == A3Kind.mid) _findClue(Act3Rules.clueStory);
      final place = e.place;
      if (!e.kind.boss && e.kind != A3Kind.floor && place != null && !clueFound(Act3Rules.clueSearch)) {
        final roll = 'clueRoll:$place:$_a3Day';
        if (!_act3.has(roll)) {
          _act3 = _act3.flag(roll);
          if (_random.nextDouble() < Act3Rules.clueSearchChance) {
            _findClue(Act3Rules.clueSearch);
            lines.add('낡은 이정표를 찾았어요 · 길의 단서');
          }
        }
      }
    }
    // #580 게시판 호위 습격을 이기면 금화 더 · 호위 동료 경험치 +10%
    if (e.kind == A3Kind.escort && _board.ambush) {
      final bonus = _board.ambushGold;
      final ids = [for (final a in escortAmbushAllies) a.id];
      await _grant(bonus, 0, const {}, title: '호위 의뢰');
      lines.add('수레를 지켜 냈어요 · 금화 +$bonus');
      lines.addAll(_cartAllyExp(ids, Act3Rules.cartAmbushExp));
      await _saveAct3();
      await dropEscortAmbush();
    }
    // 마차 호위에서 돌아와 붙은 싸움을 이기면 금화 더
    if (_cartAmbush case final bonus? when e.kind != A3Kind.escort) {
      _cartAmbush = null;
      await _grant(bonus, 0, const {}, title: '마차 호위');
      lines.add('수레를 지켜 냈어요 · 금화 +$bonus');
      // #578 습격을 이기면 동료 경험치 +10%
      lines.addAll(_cartAllyExp(_cartAmbushAllies, Act3Rules.cartAmbushExp));
      _cartAmbushAllies = const [];
      await _saveAct3();
    }
    // 책장 · 조각 (보통 싸움 = 책장 · 밤 그림자 걸음, 보스 = 유성 베기, 요새 층 · 등불 = 수호의 맹세)
    final book = <MaterialId, int>{};
    if (e.kind.boss) {
      _bossBookDrops(book);
    } else {
      _fieldBookDrops(book);
    }
    if (e.kind == A3Kind.floor) _addDrop(book, MaterialId.shardGuardOath, BookDropRules.floorGuard);
    if (e.kind == A3Kind.lamp) _addDrop(book, MaterialId.shardGuardOath, BookDropRules.lampGuard);
    if (book.isNotEmpty) {
      await _grant(0, 0, book);
      lines.addAll(_bookLines(book));
    }
    await _saveAct3();
    await gainMastery(Mastery.combat, MasteryRules.fieldWin);
    _notify();
    return Act3FightResult(
      won: true,
      exp: exp,
      gold: gold,
      items: items,
      allyLevels: ups,
      firstFight: firstFight,
      lines: lines,
      tickets: tickets,
      lamp: lampNow || (reg == null && e.kind == A3Kind.lamp && tickets >= BaldrinRules.lampTickets),
      road: roadGot,
    );
  }

  /// 동료 다음 레벨까지 경험치
  int allyExpToNext(AllyData a) => Act3Rules.allyExpToNext(a.level);
}
