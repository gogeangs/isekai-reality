part of '../app_controller.dart';

/// 대장간·장비·보스 장비 ([AppController] 에서 나눔. 상태 칸은 본체에 있다)
extension SmithyOps on AppController {

  /// 가진 장비와 입은 장비
  Armory get armory => _armory;

  /// 입은 장비의 힘
  /// 공용 스킬 「튼튼한 몸」 → 최대 HP 조금 더
  GearBonus get gear {
    final g = EquipmentRules.bonusOf(_armory.worn);
    final lv = commonLevel(JobSkill.bookSturdy);
    return lv > 0 ? g.withMaxHp(JobRules.sturdyHp(lv)) : g;
  }

  Future<void> _saveArmory(Armory a) async {
    _armory = a;
    await _saveJson(AppController._armoryKey, a.toJson());
    // 최대 HP가 바뀌었을 수 있다
    await refreshVitals();
    _notify();
  }

  /// 예전 계정 — 공짜 첫 무기를 받았는데 「받은 선물」 표시가 없으면, 재료를 안 쓰고 만든
  /// 가장 오래된 무기 하나에 표시 (한 번)
  Future<void> _markFirstWeaponGift() async {
    // 마을 기록을 읽은 뒤에 돈다. 한 번 표시했으면(무기가 없었어도) 다시 보지 않음
    if (_village.contains('giftMarked')) return;
    if (!gotGift(Gift.firstWeapon) || _armory.items.any((i) => i.gift)) return;
    int no(EquipItem i) => int.tryParse(i.uid.replaceFirst('eq', '')) ?? 1 << 30;
    final cands = [
      for (final i in _armory.items)
        if (i.slot == EquipSlot.weapon && i.materialsUsed.isEmpty && !EquipmentRules.isBossGear(i.base)) i,
    ]..sort((a, b) => no(a).compareTo(no(b)));
    if (cands.isNotEmpty) {
      final g = cands.first;
      await _saveArmory(_armory.copyWith(items: [
        for (final i in _armory.items) i.uid == g.uid ? i.copyWith(gift: true) : i,
      ]));
    }
    await _markVillage(['giftMarked']);
  }

  /// 첫 무기는 공짜: 새로 시작한 사람이 무기를 아직 안 가졌을 때 한 번
  bool get firstWeaponFree =>
      !_legacyGates &&
      featureOpen(Feature.smithy) &&
      !gotGift(Gift.firstWeapon) &&
      !_armory.items.any(
          (i) => EquipmentRules.info(i.base).slot == EquipSlot.weapon);

  bool _isFreeCraft(EquipBase base, MaterialId? rare) =>
      rare == null &&
      firstWeaponFree &&
      EquipmentRules.info(base).slot == EquipSlot.weapon &&
      !EquipmentRules.isBossGear(base) &&
      !TierGearRules.isTier(base);

  /// 만들 수 있는지 (재료·마석). [rare] 는 더 넣을 귀한 재료.
  CraftCheck canCraft(EquipBase base, {MaterialId? rare}) {
    final info = EquipmentRules.info(base);
    final p = player;
    // 첫 무기 무료(Lv.3 안내)는 가방이 가득해도 만들 수 있게 — 안내가 막히지 않게
    // 만들자마자 입으면 칸을 차지하지 않는다
    if (_isFreeCraft(base, rare)) return CraftCheck.ok;
    // 단계 장비는 그 막 이야기가 열린 뒤
    if (TierGearRules.tierOf(base) case final t? when !tierOpen(t)) return CraftCheck.materials;
    // 묶음 115 사냥 장비는 그 전리품을 한 번이라도 얻은 뒤에
    if (HuntGearRules.isHunt(base) && !huntGearShown(base)) return CraftCheck.materials;
    for (final e in info.recipe.entries) {
      if (p.materialCount(e.key) < e.value) return CraftCheck.materials;
    }
    if (rare != null) {
      final need = (info.recipe[rare] ?? 0) + 1;
      if (p.materialCount(rare) < need) return CraftCheck.materials;
    }
    if (p.manaStones < info.manaStones) return CraftCheck.manaStones;
    if (info.gold > 0 && p.gold < info.gold) return CraftCheck.gold;
    if (bagFree <= 0) return CraftCheck.bagFull;
    return CraftCheck.ok;
  }

  /// 묶음 115 사냥 장비가 제작 목록에 보이는지: 그 전리품을 한 번이라도 얻었으면
  bool huntGearShown(EquipBase b) {
    final t = HuntGearRules.trophyOf(b);
    return player.materialCount(t) > 0 || _history.any((d) => (d.gains[t.name] ?? 0) > 0);
  }

  /// 그 단계 장비가 열렸는지 (철은 늘, 은 2막 · 흑철 3막 · 미스릴 4막 이야기)
  bool tierOpen(GearTier t) => oreAct >= t.act;

  /// 대장간에서 장비를 만든다. 만든 장비를 돌려준다 (못 만들면 null).
  Future<EquipItem?> craft(EquipBase base, {MaterialId? rare}) =>
      _serial(() async {
    if (canCraft(base, rare: rare) != CraftCheck.ok) return null;
    final info = EquipmentRules.info(base);
    final free = _isFreeCraft(base, rare);
    final used = free
        ? <String, int>{}
        : <String, int>{
            for (final e in info.recipe.entries) e.key.name: e.value,
            if (rare != null) rare.name: (info.recipe[rare] ?? 0) + 1,
          };
    if (free) {
      await _markGift(Gift.firstWeapon);
    } else {
      final today = await _todayRecord();
      await _save(today.copyWith(
        spends: DailyRecord.addCounts(today.spends, {
          ...used,
          if (info.manaStones > 0) Wallet.manaStone: info.manaStones,
          if (info.gold > 0) Wallet.gold: info.gold,
        }),
      ));
    }
    final a = _armory;
    // 명장의 손길 → 좋은 등급이 나오기 쉬움 · 명검 벼리기(무기) → 추가 능력치 하나 더 (숨김)
    final isWeapon = info.slot == EquipSlot.weapon;
    final touch = await _consumeSkill(JobSkill.masterTouch);
    final blade = isWeapon && await _consumeSkill(JobSkill.masterBlade);
    final grade =
        // 그 장비 종류의 대장일 숙련도만큼 좋은 등급이 조금 더 (숨김)
        EquipmentRules.rollGrade(_random,
            rare: rare != null,
            bonus: smithGradeBonus(base) +
                (touch
                    ? JobRules.masterTouchGrade *
                        skillPower(JobSkill.masterTouch)
                    : 0));
    // 대장간 제작 · 단계 장비도 새 표 (그 단계의 막). 묶음 115 사냥 장비는 지금 막 · 그 몬스터가 잘 주는 능력 4배
    final huntMon = HuntGearRules.monsterOf[base];
    final act = huntMon != null ? oreAct : TierGearRules.tierOf(base)?.act ?? 1;
    final extras = EquipmentRules.rollExtras(grade, _random, act: act, monster: huntMon);
    if (blade) {
      final keys = [
        for (final k in EquipmentRules.statKeys)
          if (!extras.containsKey(k)) k,
      ];
      if (keys.isNotEmpty) {
        extras[keys[_random.nextInt(keys.length)]] =
            1 + _random.nextInt(2 + skillLevel(JobSkill.masterBlade));
      }
    }
    // 룬 대장장이 → 가끔 속성이 붙음 (숨김)
    final rune = _pairRoll('runesmith', JobRules.runesmithElement)
        ? Element.values[_random.nextInt(Element.values.length)]
        : null;
    final item = EquipItem(
      uid: 'eq${a.nextId}',
      base: base,
      grade: grade,
      extras: extras,
      extraAct: act,
      extraMon: huntMon?.name,
      materialsUsed: used,
      element: rune,
      // 공짜 첫 무기는 받은 선물 (거래소에 못 올림)
      gift: free,
    );
    await _saveArmory(a.copyWith(
      items: [...a.items, item],
      crafts: a.crafts + 1,
      nextId: a.nextId + 1,
    ));
    await gainMastery(Mastery.smith, MasteryRules.craft,
        details: [MasteryRules.smithKey(MasteryRules.smithKind(base))]);
    await _npcUse(Npc.dorgun);
    return item;
  });

  // ───────────── 보스 장비 만들기

  /// 보스 장비를 만들 수 있는지 — 대장장이가 주 직업이거나 보조 직업일 때만 (한 곳에서 판단)
  bool get bossSmith => mainJob == JobId.blacksmith || subJobs.contains(JobId.blacksmith);

  /// 방금 강화 실패가 무사했는지 (대장장이·집중 단조)
  bool get lastEnhanceSafe => _lastEnhanceSafe;

  /// 이 세트의 보스를 잡아 봤는지 (못 잡은 보스의 세트는 그림자로 숨김)
  bool bossSetOpen(BossSet s) => switch (s) {
        // 하이랜드 수호자를 하나라도 쓰러뜨리면
        BossSet.sky => _highland.beaten.isNotEmpty,
        // 파티 보스 재료가 하나라도 생기면
        BossSet.party => PartyRules.bosses
            .any((b) => player.materialCount(PartyRules.bossMat(b)) > 0 || _armory.items.any((i) => BossGearRules.setOf(i.base) == BossSet.party)),
        _ => purifiedEver.contains(BossGearRules.info(s).boss),
      };

  /// 이 부위를 이미 만든 적이 있는지 (가진 것 중에)
  bool hasBossPart(EquipBase base) => _armory.items.any((i) => i.base == base);

  CraftCheck canCraftBoss(EquipBase base) {
    final set = BossGearRules.setOf(base);
    if (set == null || !bossSetOpen(set) || set == BossSet.ash) {
      return CraftCheck.materials;
    }
    if (!bossSmith) return CraftCheck.notSmith;
    final c = BossGearRules.partCost(base);
    final p = player;
    for (final e in c.mats.entries) {
      if (p.materialCount(e.key) < e.value) return CraftCheck.materials;
    }
    if (p.gold < c.gold) return CraftCheck.gold;
    if (bagFree <= 0) return CraftCheck.bagFull;
    return CraftCheck.ok;
  }

  /// 보스 장비를 만든다. 실패하면 금화 절반과 조각 일부를 잃고 전용 재료는 돌려받는다.
  /// 처음부터 그 보스 속성이 입혀져 있다 (일반 장비처럼 바꾸기·추출·강화 가능).
  Future<BossCraftResult?> craftBoss(EquipBase base) =>
      _serial(() async {
    if (canCraftBoss(base) != CraftCheck.ok) return null;
    final set = BossGearRules.info(BossGearRules.setOf(base)!);
    final slot = EquipmentRules.info(base).slot;
    final c = BossGearRules.partCost(base);
    final failed = _random.nextDouble() < BossGearRules.failChance();
    final today = await _todayRecord();
    if (failed) {
      final loss = BossGearRules.failLossOf(base);
      await _save(today.copyWith(
        spends: DailyRecord.addCounts(today.spends, {
          BossGearRules.shardOf(base).name: loss.shards,
          Wallet.gold: loss.gold,
        }),
      ));
      return BossCraftResult(
          line: '${BossGearRules.failLines[_random.nextInt(BossGearRules.failLines.length)]} '
              '(${Materials.info(BossGearRules.shardOf(base)).name} ${loss.shards}개 · 금화 ${loss.gold}을 잃었어요)');
    }
    final used = <String, int>{
      for (final e in c.mats.entries) e.key.name: e.value,
    };
    await _save(today.copyWith(
      spends: DailyRecord.addCounts(today.spends, {...used, Wallet.gold: c.gold}),
    ));
    final a = _armory;
    final grade = EquipmentRules.rollGrade(_random,
        rare: true, bonus: smithGradeBonus(base));
    final item = EquipItem(
      uid: 'eq${a.nextId}',
      base: base,
      grade: grade,
      // 보스 세트는 예전 5능력 (세트 효과와 겹치지 않게)
      extras: EquipmentRules.rollExtras(grade, _random, legacy: true),
      materialsUsed: used,
      element: set.id == BossSet.sky
          ? HighlandRules.partElement(slot)
          : set.element,
    );
    await _saveArmory(a.copyWith(
      items: [...a.items, item],
      crafts: a.crafts + 1,
      nextId: a.nextId + 1,
    ));
    await gainMastery(Mastery.smith, MasteryRules.craft,
        details: [MasteryRules.smithKey(MasteryRules.smithKind(base))]);
    await _npcUse(Npc.dorgun);
    return BossCraftResult(item: item);
  });

  /// 집중 단조로 오르는 성공률 (단계마다 조금 더)
  double get focusForgeBoost =>
      JobRules.focusForgeChance * skillPower(JobSkill.focusForge);

  /// 화면에 보이는 강화 성공률 (집중 단조를 써 두면 오른 값)
  double enhanceChanceShown(int to) => math.min(
      1.0,
      EquipmentRules.enhanceChance(to) +
          _smithEnhance +
          (skillPending(JobSkill.focusForge) ? focusForgeBoost : 0));

  /// 대장간 ★3 → 강화가 조금 쉬워짐 (화면 %에도)
  double get _smithEnhance =>
      _star(Building.smithy, 3) ? BuildingRules.smithEnhance : 0;

  /// 강화할 수 있는지
  CraftCheck canEnhance(EquipItem item) {
    if (item.enhance >= EquipmentRules.maxEnhance) return CraftCheck.maxed;
    final need = EquipmentRules.enhanceNeeds(item, item.enhance + 1, act: oreAct);
    final p = player;
    if (p.manaStones < need.manaStones) return CraftCheck.manaStones;
    if (p.gold < need.gold) return CraftCheck.gold;
    for (final e in need.materials.entries) {
      if (p.materialExact(e.key) < e.value) return CraftCheck.materials;
    }
    return CraftCheck.ok;
  }

  /// 강화한다. 성공하면 true. 실패해도 장비는 그대로 (비용만 쓴다).
  /// [whetstone]: 도르군의 숫돌로 꼭 성공
  Future<bool?> enhance(String uid, {bool whetstone = false}) =>
      _serial(() async {
    final item = _armory.byUid(uid);
    if (item == null || canEnhance(item) != CraftCheck.ok) return null;
    final sure = whetstone && whetstones > 0;
    if (sure) await _useWhetstone();
    final to = item.enhance + 1;
    // 부위 · 등급마다 재료
    final need = EquipmentRules.enhanceNeeds(item, to, act: oreAct);
    final cost = (manaStones: need.manaStones, gold: need.gold);
    final spend = {for (final e in need.materials.entries) e.key.name: e.value};
    final today = await _todayRecord();
    await _save(today.copyWith(
      spends: DailyRecord.addCounts(today.spends,
          {Wallet.manaStone: cost.manaStones, Wallet.gold: cost.gold, ...spend}),
    ));
    // 집중 단조 → 성공률이 오르고(화면 %에도), 실패해도 무사 (쓴 마석·금화를 돌려받음)
    final focus = await _consumeSkill(JobSkill.focusForge);
    final ok = sure ||
        _random.nextDouble() <
            EquipmentRules.enhanceChance(to) +
                _smithEnhance +
                (focus ? focusForgeBoost : 0);
    var safe = false;
    if (!ok && focus) {
      safe = true;
      final t = await _todayRecord();
      await _save(t.copyWith(
        gains: DailyRecord.addCounts(t.gains,
            {Wallet.manaStone: cost.manaStones, Wallet.gold: cost.gold, ...spend}),
      ));
    }
    _lastEnhanceSafe = safe;
    await _saveArmory(_armory.replace(item.copyWith(
      enhance: ok ? to : item.enhance,
      enhanceManaSpent: item.enhanceManaSpent + (safe ? 0 : cost.manaStones),
      enhanceMats: safe ? item.enhanceMats : DailyRecord.addCounts(item.enhanceMats, spend),
    )));
    // 숙련도는 쌓이지만 강화 성공률에는 넣지 않는다 (화면 「성공 ○○%」와 같게)
    await gainMastery(Mastery.smith, MasteryRules.enhance,
        details: [MasteryRules.smithKey(MasteryRules.smithKind(item.base))]);
    await _npcUse(Npc.dorgun);
    await _npcTally(NpcTally.enhance);
    // 도르군 — 강화에 성공했을 때
    if (ok) await _smallTrigger(Npc.dorgun);
    return ok;
  });

  /// 내구도를 다 고친다
  Future<bool> repair(String uid) =>
      _serial(() async {
    final item = _armory.byUid(uid);
    if (item == null) return false;
    final cost = masteryRepairCost(item);
    if (cost <= 0 || player.gold < cost) return false;
    final today = await _todayRecord();
    await _save(today.copyWith(
      spends: DailyRecord.addCounts(today.spends, {Wallet.gold: cost}),
    ));
    await _saveArmory(_armory.replace(
        item.copyWith(durability: EquipmentRules.maxDurability)));
    await gainMastery(Mastery.smith, MasteryRules.repair,
        details: [MasteryRules.smithKey(MasteryRules.smithKind(item.base))]);
    await _npcUse(Npc.dorgun);
    return true;
  });

  /// 대장간 장비 속성 작업 (NPC 도르군).
  /// 실패하면 금화만 잃고 빛나는 속성 코어는 돌려받는다. 장비와 원래 속성은 그대로.
  /// 속성 강화에 더 넣을 특산물 (가진 것 중 가장 많은 것, 없으면 null)
  MaterialId? get extraSpecialty {
    MaterialId? best;
    for (final m in EstateDevRules.specialties) {
      if (player.materialCount(m) > 0 && (best == null || player.materialCount(m) > player.materialCount(best))) best = m;
    }
    return best;
  }

  /// [special]: 속성 강화에 특산물 1개를 더 넣으면 실패 확률이 절반 (숨김)
  Future<SmithResult> smith(String uid, SmithAction act, {Element? to, bool special = false}) =>
      _serial(() async {
    final item = _armory.byUid(uid);
    if (item == null) return SmithResult.cannot;
    final el = item.element;
    final coreEl = switch (act) {
      SmithAction.apply || SmithAction.change => to,
      SmithAction.extract || SmithAction.upgrade => el,
    };
    final ok = switch (act) {
      SmithAction.apply => el == null && to != null,
      SmithAction.change => el != null && to != null && to != el,
      SmithAction.extract => el != null,
      SmithAction.upgrade => el != null && item.elementLevel < SmithRules.maxLevel,
    };
    if (!ok || coreEl == null) return SmithResult.cannot;
    final core = EquipmentRules.imbueCore(coreEl);
    final gold = SmithRules.gold(act);
    final cores = SmithRules.cores(act);
    if (player.gold < gold || player.materialCount(core) < cores) {
      return SmithResult.cannot;
    }
    final extra = special && act == SmithAction.upgrade ? extraSpecialty : null;
    final failed = _random.nextDouble() <
        SmithRules.failChance(act, level: item.elementLevel) * (extra != null ? 0.5 : 1);
    final today = await _todayRecord();
    await _save(today.copyWith(
      spends: DailyRecord.addCounts(today.spends, {
        Wallet.gold: gold,
        if (!failed && cores > 0) core.name: cores,
        if (extra != null) extra.name: 1,
      }),
    ));
    if (failed) return SmithResult.failed;
    switch (act) {
      case SmithAction.apply:
        await _saveArmory(_armory.replace(item.copyWith(element: to, elementLevel: 0)));
      case SmithAction.change:
        await _saveArmory(_armory.replace(item.copyWith(element: to)));
      case SmithAction.extract:
        await _saveArmory(_armory.replace(item.copyWith(clearElement: true)));
        await _grant(0, 0, {core: 1});
      case SmithAction.upgrade:
        await _saveArmory(_armory.replace(
            item.copyWith(elementLevel: item.elementLevel + 1)));
    }
    // 대장간에서 속성을 부여하면(입히기·바꾸기) 그 속성 점수 (룬 새기기는 아님)
    if ((act == SmithAction.apply || act == SmithAction.change) && to != null) {
      await _gainElement(to, ElementRules.imbueScore);
    }
    await _npcUse(Npc.dorgun);
    return SmithResult.ok;
  });

  /// 분해한다 (재료 절반과 마석 1, 강화 마석 절반을 돌려받는다)
  Future<bool> disassemble(String uid) =>
      _serial(() async {
    final item = _armory.byUid(uid);
    if (item == null) return false;
    final back = EquipmentRules.salvage(item);
    await _grant(0, back.manaStones, back.materials);
    final a = _armory;
    await _saveArmory(a.copyWith(
      items: [for (final i in a.items) if (i.uid != uid) i],
      equipped: {
        for (final e in a.equipped.entries)
          if (e.value != uid) e.key: e.value,
      },
    ));
    await _npcUse(Npc.dorgun);
    return true;
  });

  /// #594 여러 개를 한꺼번에 분해 — 하나씩 차례로, 실패하면 거기서 멈춤.
  /// 확정으로 돌려받는 것과 덤(장비마다 한 번, 화면에 미리 보이지 않음)을 따로 돌려준다
  Future<SalvageResult> salvageMany(List<String> uids) => _serial(() async {
        var done = 0;
        var mana = 0, bonusMana = 0;
        final mats = <MaterialId, int>{};
        final bonus = <MaterialId, int>{};
        for (final uid in uids) {
          final item = _armory.byUid(uid);
          // 입고 있는 장비 · 없는 장비는 분해하지 않음 (거기서 멈춤)
          if (item == null || _armory.isWorn(item)) break;
          try {
            final back = EquipmentRules.salvage(item);
            final extra = SalvageRules.roll(item, _random);
            final give = {...back.materials};
            if (extra?.material case final m?) give[m] = (give[m] ?? 0) + 1;
            await _grant(0, back.manaStones + (extra?.manaStones ?? 0), give, title: '분해한 재료');
            final a = _armory;
            await _saveArmory(a.copyWith(items: [for (final i in a.items) if (i.uid != uid) i]));
            await _npcUse(Npc.dorgun);
            mana += back.manaStones;
            back.materials.forEach((m, v) => mats[m] = (mats[m] ?? 0) + v);
            if (extra != null) {
              bonusMana += extra.manaStones;
              if (extra.material case final m?) bonus[m] = (bonus[m] ?? 0) + 1;
            }
            done++;
          } catch (e) {
            debugPrint('분해 실패 ($uid): $e');
            break;
          }
        }
        return SalvageResult(
            count: done, manaStones: mana, materials: mats, bonusManaStones: bonusMana, bonus: bonus);
      });

  /// #590 세공 — 추가 능력 줄을 다시 뽑는다. [gems]: 고른 보석 (모두 2개) · [lock]: 그대로 둘 줄
  RefineCheck canRefine(EquipItem it, {Map<MaterialId, int> gems = const {}, String? lock}) {
    if (!RefineRules.canRefine(it)) return RefineCheck.notAllowed;
    if (lock != null && (!RefineRules.canLock(it) || !it.extras.containsKey(lock))) return RefineCheck.notAllowed;
    final p = player;
    final n = gems.values.fold(0, (a, b) => a + b);
    if (n != RefineRules.gems) return RefineCheck.gems;
    for (final e in gems.entries) {
      if (!RefineRules.gemList.contains(e.key) || p.materialExact(e.key) < e.value) return RefineCheck.gems;
    }
    if (p.gold < RefineRules.gold(it.grade)) return RefineCheck.gold;
    if (p.materialExact(MaterialId.starIron) < RefineRules.starIron(it.grade)) return RefineCheck.materials;
    if (lock != null && p.materialExact(MaterialId.goldOre) < RefineRules.lockGoldOre) return RefineCheck.materials;
    return RefineCheck.ok;
  }

  /// 가진 보석 수 (열 가지 합)
  int get gemsOwned => RefineRules.gemList.fold(0, (a, m) => a + player.materialExact(m));

  Future<EquipItem?> refine(String uid, {required Map<MaterialId, int> gems, String? lock}) => _serial(() async {
        final item = _armory.byUid(uid);
        if (item == null || canRefine(item, gems: gems, lock: lock) != RefineCheck.ok) return null;
        final today = await _todayRecord();
        await _save(today.copyWith(
          spends: DailyRecord.addCounts(today.spends, {
            for (final e in gems.entries)
              if (e.value > 0) e.key.name: e.value,
            Wallet.gold: RefineRules.gold(item.grade),
            if (RefineRules.starIron(item.grade) > 0) MaterialId.starIron.name: RefineRules.starIron(item.grade),
            if (lock != null) MaterialId.goldOre.name: RefineRules.lockGoldOre,
          }),
        ));
        final extras = RefineRules.reroll(item, _random, lock: lock, fallbackAct: oreAct);
        final next = item.copyWith(extras: extras, extraAct: RefineRules.actOf(item, oreAct));
        await _saveArmory(_armory.replace(next));
        await gainMastery(Mastery.smith, MasteryRules.enhance,
            details: [MasteryRules.smithKey(MasteryRules.smithKind(item.base))]);
        await _npcUse(Npc.dorgun);
        return next;
      });

  /// 입는다 (같은 부위의 장비는 벗는다)
  Future<void> equip(String uid) =>
      _serial(() async {
    final item = _armory.byUid(uid);
    if (item == null) return;
    await _saveArmory(
        _armory.copyWith(equipped: {..._armory.equipped, item.slot: uid}));
  });

  /// 「바로 입기」 — 못 입으면 이유 (입으면 null)
  Future<String?> tryEquip(String uid) async {
    final item = _armory.byUid(uid);
    if (item == null) return '가방에서 찾을 수 없어요';
    if (_armory.isWorn(item)) return null;
    await equip(uid);
    return _armory.isWorn(item) ? null : '지금은 입을 수 없어요';
  }

  /// 벗는다. 벗은 장비는 가방 한 칸을 쓰므로, 가방이 가득하면 벗지 않는다 (false)
  Future<bool> unequip(EquipSlot slot) =>
      _serial(() async {
    if (_armory.equipped[slot] == null) return false;
    if (bagFree <= 0) return false;
    await _saveArmory(_armory.copyWith(equipped: {
      for (final e in _armory.equipped.entries)
        if (e.key != slot) e.key: e.value,
    }));
    return true;
  });

  /// 싸울 때마다 입은 장비의 내구도가 준다 (대장장이 튼튼한 손: 가끔 닳지 않음)
  Future<void> _wear(int n) async {
    final worn = _armory.worn;
    if (worn.isEmpty) return;
    if (_jobRoll(JobId.blacksmith, JobRules.blacksmithWear)) return;
    // 꼼꼼한 손질 — 닳는 몫이 가끔 하나씩 빠짐
    final careful = commonLevel(JobSkill.bookCareful);
    if (careful > 0) {
      var keep = 0;
      for (var i = 0; i < n; i++) {
        if (_random.nextDouble() >= JobRules.carefulSave(careful)) keep++;
      }
      n = keep;
      if (n <= 0) return;
    }
    // 장비 「덜 닳음」 — 닳는 몫마다 그 확률로 빠짐
    final less = gear.exOf(ExtraRules.wear);
    if (less > 0) {
      var keep = 0;
      for (var i = 0; i < n; i++) {
        if (_random.nextDouble() >= less) keep++;
      }
      n = keep;
      if (n <= 0) return;
    }
    var a = _armory;
    var broke = false;
    for (final item in worn) {
      final d = math.max(0, item.durability - n);
      if (d == 0 && item.durability > 0) broke = true;
      a = a.replace(item.copyWith(durability: d));
    }
    _armory = a;
    await _saveJson(AppController._armoryKey, a.toJson());
    // 도르군 — 장비 내구도가 0이 됐을 때
    if (broke) await _smallTrigger(Npc.dorgun);
  }
}
