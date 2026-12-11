part of '../app_controller.dart';

/// 연금술 공방·물약·변환·가공 ([AppController] 에서 나눔. 상태 칸은 본체에 있다)
extension AlchemyOps on AppController {

  AlchemyState get alchemy => _alc;

  Future<void> _saveAlc(AlchemyState a) async {
    _alc = a;
    await _saveJson(AppController._alchemyKey, a.toJson());
    _notify();
  }

  /// 가방 칸을 쓰는 그 밖의 것 (나중에 더할 자리)
  List<int> _extraBagCounts() => const []; // #567 걸음 주머니는 가방 칸을 쓰지 않음

  /// 읽지 않은 레시피 쪽지
  int get recipeNotes => _pets.recipeNotes;

  /// 「우연」 레시피 쪽지 (의뢰 · 길가 발견 · 던전 · 희귀/전설 몬스터 · 걸음 주머니 · 감정 렌즈).
  /// 하루 1장까지 — 받은 날이면 굴리지 않는다. 받았으면 true
  Future<bool> _maybeNote(double chance) async {
    final now = _clock();
    final day = DailyRecord.dayKeyOf(now);
    if (_alc.luckNoteDay == day) return false;
    // 연금술사(주 · 보조)나 직업 각성 전이 아니면 확률 1/3 · 일주일에 1장 (월요일 새로)
    final often = notesOften;
    final week = DailyRecord.dayKeyOf(DateTime(now.year, now.month, now.day - (now.weekday - 1)));
    if (!often && _alc.luckNoteWeek == week) return false;
    if (_random.nextDouble() >= (often ? chance : chance * AlchemyRules.noteOtherShare)) return false;
    await _saveAlc(_alc.copyWith(luckNoteDay: day, luckNoteWeek: week));
    await _savePets(_pets.copyWith(recipeNotes: _pets.recipeNotes + 1));
    return true;
  }

  /// 레시피 쪽지를 자주 찾는 사람 (연금술사 주 · 보조 · 직업 각성 전)
  bool get notesOften =>
      !_jobs.awakened || mainJob == JobId.alchemist || subJobs.contains(JobId.alchemist);

  /// 레시피 책에 보이는 물약 (처음부터 공개 + 발견 + 쪽지)
  /// 연금술사가 아니면 연금술사 물약은 숨김 (아는 것은 그대로 남음)
  List<PotionId> get knownRecipes => [
        for (final p in AlchemyRules.all)
          if ((p.public ||
                  _alc.discovered.contains(p.id.name) ||
                  _alc.noted.contains(p.id.name) ||
                  _treatKnown(p.id)) &&
              (jobsOpen || !AlchemyRules.needsJobs(p.id)) &&
              canBrewKind(p.id))
            p.id,
      ];

  /// #591 펫 간식 두 가지는 정령과 헤어진 뒤(펫 간식이 보이는 때)부터 앎 — 쪽지 없이
  bool _treatKnown(PotionId id) => AlchemyRules.isPetTreat(id) && farewellDone;

  /// #563 알아냈지만 연금술사가 아니라 지금은 못 만드는 레시피 (흐리게 「연금술사만」 · 연금술사가 되면 다시 씀)
  List<PotionId> get lockedRecipes => [
        for (final p in AlchemyRules.all)
          if (!canBrewKind(p.id) &&
              (p.public || _alc.discovered.contains(p.id.name) || _alc.noted.contains(p.id.name)) &&
              (jobsOpen || !AlchemyRules.needsJobs(p.id)))
            p.id,
      ];

  /// 연금술사 물약을 만들 수 있는지 (직업 각성 전이거나 연금술사 주 · 보조)
  bool get alchemistBrews => !_jobs.awakened || mainJob == JobId.alchemist || subJobs.contains(JobId.alchemist);
  bool canBrewKind(PotionId id) => alchemistBrews || !AlchemyRules.alchemistOnly(id);

  /// 연금술사가 아닐 때 레시피 책 아래 한 줄의 수 (연금술사만 만드는 물약 가짓수)
  int get alchemistOnlyCount => alchemistBrews
      ? 0
      : [
          for (final p in AlchemyRules.all)
            if (AlchemyRules.alchemistOnly(p.id) &&
                !AlchemyRules.rewardOnly(p.id) &&
                (jobsOpen || !AlchemyRules.needsJobs(p.id)))
              p
        ].length;

  /// 넣은 재료로 되는 물약 (마나 물약은 직업 각성 뒤에만)
  ({PotionId id, bool perfect})? _brewMatch(List<MaterialId> put) {
    // 영지 특산물은 더 넣는 재료 — 빼고 레시피를 맞춤
    final base = [for (final x in put) if (!AlchemyRules.isAdditive(x)) x];
    // 약초 7종은 모두 「약초」 칸에 맞음
    final m = AlchemyRules.match(AlchemyRules.asRecipe(base.isEmpty ? put : base));
    if (m != null && !jobsOpen && AlchemyRules.needsJobs(m.id)) return null;
    // #591 펫 간식은 정령과 헤어진 뒤에만
    if (m != null && AlchemyRules.isPetTreat(m.id) && !farewellDone) return null;
    // 연금술사가 아니면 연금술사 물약은 수상한 물약
    if (m != null && !canBrewKind(m.id)) return null;
    // 부탁 보상 레시피는 배우기 전엔 끓여도 되지 않는다
    if (m != null &&
        AlchemyRules.rewardOnly(m.id) &&
        !_alc.discovered.contains(m.id.name)) {
      return null;
    }
    return m;
  }

  /// 최상 품질로 만들어 본 물약
  bool madeBest(PotionId id) => _alc.bestMade.contains(id.name);

  /// 레시피 재료가 모두 있는지 (「아무 약초」는 약초 합계로)
  bool hasRecipeMats(PotionId id) => recipeFill(id) != null;

  /// 레시피대로 넣을 재료 (만들어 본 레시피는 순서대로, 「아무 약초」는 잘 맞는
  /// 약초 → 가장 많은 약초). 모자라면 null
  List<MaterialId>? recipeFill(PotionId id) {
    final info = AlchemyRules.info(id);
    final order = recipeDiscovered(id)
        ? info.recipe
        : ([...info.recipe]..sort((a, b) => a.index.compareTo(b.index)));
    final left = <MaterialId, int>{};
    int have(MaterialId m) => left[m] ?? player.materialCount(m);
    final out = <MaterialId>[];
    for (final m in order) {
      MaterialId? pick;
      if (m == MaterialId.herb) {
        final best = AlchemyRules.bestHerb(id);
        final herbs = [...Materials.herbGroup]..sort((a, b) => have(b).compareTo(have(a)));
        pick = best != null && have(best) > 0
            ? best
            : herbs.firstWhere((h) => have(h) > 0, orElse: () => MaterialId.herb);
        if (have(pick) <= 0) return null;
      } else {
        if (have(m) <= 0) return null;
        pick = m;
      }
      left[pick] = have(pick) - 1;
      out.add(pick);
    }
    return out;
  }

  /// 재료·개수를 아는지 (쪽지로만 알면 아직 만들어 보지 않은 것)
  bool recipeDiscovered(PotionId id) =>
      AlchemyRules.info(id).public || _alc.discovered.contains(id.name) || _treatKnown(id);

  /// 쪽지를 읽는다: 아직 모르는 물약 하나의 재료·개수 (순서는 빼고)
  Future<PotionId?> readNote() async {
    if (_pets.recipeNotes <= 0) return null;
    final unknown = [
      for (final p in AlchemyRules.all)
        if (!p.public &&
            !AlchemyRules.isPetTreat(p.id) &&
            !AlchemyRules.rewardOnly(p.id) &&
            !_alc.discovered.contains(p.id.name) &&
            !_alc.noted.contains(p.id.name) &&
            (jobsOpen || !AlchemyRules.needsJobs(p.id)) &&
            canBrewKind(p.id))
          p.id,
    ];
    if (unknown.isEmpty) return null;
    final id = unknown[_random.nextInt(unknown.length)];
    await _savePets(_pets.copyWith(recipeNotes: _pets.recipeNotes - 1));
    await _saveAlc(_alc.copyWith(noted: [..._alc.noted, id.name]));
    await _npcTally(NpcTally.newRecipe);
    return id;
  }

  /// 다음 가마솥 값 (더 살 수 없으면 null)
  int? get cauldronGold => AlchemyRules.cauldronGold(_alc.cauldrons);
  int get cauldronStone => AlchemyRules.cauldronStone(_alc.cauldrons);

  Future<bool> buyCauldron() =>
      _serial(() async {
    final gold = cauldronGold;
    final stone = cauldronStone;
    if (gold == null || player.gold < gold) return false;
    if (player.materialCount(MaterialId.labyrinthStone) < stone) return false;
    final today = await _todayRecord();
    await _save(today.copyWith(
        spends: DailyRecord.addCounts(today.spends, {
      Wallet.gold: gold,
      if (stone > 0) MaterialId.labyrinthStone.name: stone,
    })));
    await _saveAlc(_alc.copyWith(cauldrons: _alc.cauldrons + 1));
    return true;
  });

  /// 가마솥 [slot] 에 재료를 넣고 끓인다 (넣은 순서가 중요)
  Future<bool> startBrew(int slot, List<MaterialId> put) =>
      _serial(() async {
    if (slot < 0 || slot >= cauldronCount || _alc.brews.containsKey(slot)) {
      return false;
    }
    // 영지 특산물 하나는 칸 밖으로 더 넣을 수 있음
    final adds = put.where(AlchemyRules.isAdditive).length;
    if (put.isEmpty || adds > 1 || put.length - adds > AlchemyRules.maxIngredients) return false;
    final need = <MaterialId, int>{};
    for (final m in put) {
      need[m] = (need[m] ?? 0) + 1;
    }
    for (final e in need.entries) {
      if (player.materialCount(e.key) < e.value) return false;
    }
    final match = _brewMatch(put);
    // 그 물약 연금술 숙련도 → 재료 하나를 가끔 안 씀 (숨김)
    if (match != null &&
        _masteryRoll(MasteryRules.brewSave *
            _detailFrac(MasteryRules.potionKey(match.id)))) {
      final k = need.keys.first;
      need[k] = need[k]! - 1;
      if (need[k]! <= 0) need.remove(k);
    } else if (match != null && need.isNotEmpty && _elielSaves) {
      // 엘리엘과 단짝이면 가끔 재료 하나 덜 (숨김)
      final k = need.keys.last;
      need[k] = need[k]! - 1;
      if (need[k]! <= 0) need.remove(k);
    }
    final today = await _todayRecord();
    await _save(today.copyWith(
        spends: DailyRecord.addCounts(
            today.spends, {for (final e in need.entries) e.key.name: e.value})));
    var minutes = (match == null
            ? AlchemyRules.suspiciousMinutes
            : AlchemyRules.info(match.id).minutes)
        .toDouble();
    // 연금술사 센 불 → 덜 끓음 · 즉석 연성 → 바로 완성 · 레시피 직감 → 처음 보는
    // 조합이면 레시피 쪽지 (숨김)
    minutes *= 1 - JobRules.alchemistTime * jobTrait(JobId.alchemist);
    // 연금술 공방 ★2 → 끓는 시간이 짧아짐 (숨김)
    if (_star(Building.alchemy, 2)) minutes *= BuildingRules.brewTime;
    if (await _consumeSkill(JobSkill.instantBrew)) minutes = 0;
    if (await _consumeSkill(JobSkill.recipeHunch) &&
        (match == null || !recipeDiscovered(match.id))) {
      await _savePets(_pets.copyWith(recipeNotes: _pets.recipeNotes + 1));
    }
    final now = _clock();
    final ready = now.add(Duration(seconds: (minutes * 60).round()));
    await _saveAlc(_alc.copyWith(brews: {
      ..._alc.brews,
      slot: Brew(put: [for (final m in put) m.name], startedAt: now, readyAt: ready),
    }));
    if (ready.isAfter(now)) {
      unawaited(notifier?.schedule(
          200 + slot, ready, '물약이 다 끓었어요', '연금술 공방에서 가마솥을 확인해 보세요!'));
    }
    await _npcUse(Npc.eliel);
    return true;
  });

  /// 작업대 「만들어질 물약」 · 「끓이기 · ○분」에 보이는 끓는 시간 (스킬은 빼고)
  int brewMinutesOf(PotionId? id) {
    var minutes = (id == null ? AlchemyRules.suspiciousMinutes : AlchemyRules.info(id).minutes).toDouble();
    minutes *= 1 - JobRules.alchemistTime * jobTrait(JobId.alchemist);
    if (_star(Building.alchemy, 2)) minutes *= BuildingRules.brewTime;
    return math.max(1, minutes.round());
  }

  /// 다 끓은 가마솥 · 다 된 변환대가 있는지 (마을 연금술 공방 · 아래 「마을」 빨간 점)
  bool get alchemyReady =>
      featureOpen(Feature.alchemy) && (_alc.brews.keys.any(brewReady) || convertReady || processReady(false));

  /// 다 된 대장간 가공 (마을 대장간 빨간 점)
  bool get smithyProcessReady => processReady(true);

  bool brewReady(int slot) {
    final b = _alc.brews[slot];
    return b != null && !_clock().isBefore(b.readyAt);
  }

  /// 다 끓은 물약을 꺼낸다
  Future<BrewResult?> collectBrew(int slot) =>
      _serial(() async {
    final b = _alc.brews[slot];
    if (b == null || !brewReady(slot)) return null;
    final put = [
      for (final n in b.put)
        if (Materials.byName(n) case final m?) m,
    ];
    final brews = {..._alc.brews}..remove(slot);
    var a = _alc.copyWith(brews: brews);
    var alcRest = const <String, int>{};
    final match = _brewMatch(put);
    BrewResult result;
    if (match == null) {
      final key = '?:${AlchemyRules.comboKey(put)}';
      a = a.add(key, 1);
      result = BrewResult(suspicious: key, count: 1);
    } else {
      final info = AlchemyRules.info(match.id);
      final isNew = !recipeDiscovered(match.id);
      // 그 물약 연금술 숙련도 → 가끔 하나 더 (숨김)
      var yields = info.yields +
          (_masteryRoll(MasteryRules.brewExtra *
                      _detailFrac(MasteryRules.potionKey(match.id)) +
                  intellectCraft)
              ? 1
              : 0);
      // 풍성한 가마솥 → 하나 더 (숨김)
      if (await _consumeSkill(JobSkill.quickBrew)) yields += 1;
      // 호문쿨루스가 동행 중이면 가끔 하나 더 (따로 셈, 숨김)
      final comp = companionPet;
      if (comp != null &&
          comp.species == PetSpecies.homunculus &&
          _random.nextDouble() < PetRules.homunculusBrew(adult: comp.adult, evo: comp.evoBoost)) {
        yields += 1;
      }
      // 품질 3등급: 숙련도 보너스는 연금술사 직업 각성 뒤에 더한다
      final q = AlchemyRules.qualityWith(match.id, perfect: match.perfect, put: put);
      a = a.copyWith(
          mastery: a.mastery +
              AlchemistRules.brewPoints +
              (q == PotionQuality.best ? AlchemistRules.bestBonusPoints : 0));
      if (q == PotionQuality.best && !a.bestMade.contains(match.id.name)) {
        a = a.copyWith(bestMade: [...a.bestMade, match.id.name]);
      }
      if (info.shopItem != null &&
          (q == PotionQuality.normal || AlchemyRules.needsJobs(match.id))) {
        // 잡화상과 같은 물약은 같은 물건으로 가방에.
        // 가방이 가득하면 우편함으로
        await _admitBag({'item:${info.shopItem!.name}': yields});
      } else {
        // 공방 물약은 팔 수 없어서, 가방이 가득하면 우편함에
        final k = AlchemyRules.keyOf(match.id, q);
        final sp = _splitBag({'alc:$k': yields});
        final n = sp.fit['alc:$k'] ?? 0;
        if (n > 0) a = a.add(k, n);
        alcRest = sp.rest;
      }
      if (isNew) a = a.copyWith(discovered: [...a.discovered, match.id.name]);
      result = BrewResult(
          potion: match.id,
          perfect: match.perfect,
          quality: q,
          count: yields,
          discovered: isNew);
    }
    await _saveAlc(a);
    await _bagOverflowTo(alcRest, title: '공방 물약');
    // 엘리엘 부탁 (물약 끓이기 · 처음 보는 레시피)
    await _npcTally(NpcTally.brew);
    if (result.discovered) await _npcTally(NpcTally.newRecipe);
    await _count('brew'); // 게시판 엘리엘 쪽지
    await gainMastery(Mastery.alchemy, MasteryRules.brew,
        details: [if (match != null) MasteryRules.potionKey(match.id)]);
    // 속성 물약을 끓이면 그 속성 점수
    final pe = match == null ? null : AlchemyRules.info(match.id).element;
    if (pe != null) await _gainElement(pe, ElementRules.potionScore);
    return result;
  });

  // ───────────── 물약 이름·효과

  /// 레시피 이름 · 설명 (정령과 헤어진 뒤 정령 물약은 「펫 간식」)
  String recipeName(PotionId id) {
    AlchemyRules.petSnackLook = farewellDone;
    return AlchemyRules.displayName(id);
  }
  String recipeDescription(PotionId id) => id == PotionId.spiritPotion && farewellDone
      ? AlchemyRules.petSnackDescription
      : AlchemyRules.info(id).description;

  /// 공방 물약 키 → 이름
  String potionName(String key) {
    if (key.startsWith('?:')) return '수상한 물약';
    final k = AlchemyRules.parseKey(key);
    if (k == null) return key;
    // 품질: 좋음·최상만 이름에 붙인다
    AlchemyRules.petSnackLook = farewellDone;
    return '${AlchemyRules.displayName(k.id)}'
        '${k.quality == PotionQuality.normal ? '' : ' (${k.quality.label})'}';
  }

  String potionDescription(String key) {
    if (key.startsWith('?:')) {
      if (!_alc.knownSuspicious.contains(key)) return '마시기 전에는 무슨 효과인지 몰라요.';
      final e = AlchemyRules.suspiciousEffect(_putOf(key));
      return e.stat == null
          ? '마시면 HP가 ${e.amount}% 차요. (수상한 물약)'
          : '10분 동안 ${e.stat!.label} +${e.amount}. (수상한 물약)';
    }
    final k = AlchemyRules.parseKey(key);
    if (k == null) return '';
    if (k.id == PotionId.spiritPotion && farewellDone) {
      return '${AlchemyRules.petSnackDescription}. 품질: ${k.quality.label}';
    }
    return '${AlchemyRules.info(k.id).description} 품질: ${k.quality.label}'
        '${k.quality == PotionQuality.normal ? '' : ' (효과가 더 크고 오래가요)'}';
  }

  List<MaterialId> _putOf(String key) => [
        for (final n in key.substring(2).split('+'))
          if (Materials.byName(n) case final m?) m,
      ];

  /// 원정 MP가 [need] 만큼 모자랄 때 마실 수 있는 마나 물약 .
  /// 한 병으로 채우는 가장 작은 물약이 먼저, 한 병으로 안 되면 적은 병 수부터.
  List<ManaOption> manaOptions(int need) {
    if (need <= 0) return const [];
    final out = <ManaOption>[];
    for (final item in const [ShopItem.manaSmall, ShopItem.mana]) {
      final n = bagCount(item);
      if (n <= 0) continue;
      final per = math.max(1, (mpMax * TownRules.info(item).mpRatio).round());
      out.add(ManaOption(
          name: itemName(item), count: n, perBottle: per,
          bottles: (need / per).ceil(), item: item));
    }
    for (final e in _alc.potions.entries) {
      final info = _infoOf(e.key);
      if (info == null || info.kind != PotionKind.mana || e.value <= 0) continue;
      final m = _qualityMult(e.key);
      final per = math.max(1, (mpMax * info.mpRatio * m).round());
      out.add(ManaOption(
          name: potionName(e.key), count: e.value, perBottle: per,
          bottles: (need / per).ceil(), key: e.key));
    }
    out.sort((a, b) {
      final c = a.bottles.compareTo(b.bottles);
      return c != 0 ? c : a.perBottle.compareTo(b.perBottle);
    });
    return out;
  }

  /// [o] 를 한 병 마신다
  Future<bool> drinkMana(ManaOption o) =>
      _serial(() async {
    if (o.item != null) return await useItem(o.item!) == UseCheck.ok;
    return await drinkPotion(o.key!) == null;
  });

  PotionInfo? _infoOf(String key) {
    final k = AlchemyRules.parseKey(key);
    return k == null ? null : AlchemyRules.info(k.id);
  }

  /// 품질 배율 (보통 1, 좋음 1.25, 최상 1.5)
  double _qualityMult(String key) =>
      AlchemyRules.parseKey(key)?.quality.mult ?? 1.0;

  /// 전투에 가져가는 회복·상태이상 물약 (잡화상 물약 + 공방 물약)
  List<BattlePotion> get battlePotions {
    final out = <BattlePotion>[];
    for (final item in [ShopItem.healSmall, ShopItem.heal]) {
      final n = bagCount(item);
      if (n > 0) {
        out.add(BattlePotion(
            key: 'shop:${item.name}',
            name: TownRules.info(item).name,
            count: n,
            hpRatio: TownRules.info(item).hpRatio));
      }
    }
    for (final e in _alc.potions.entries) {
      final info = _infoOf(e.key);
      if (info == null) continue;
      final m = _qualityMult(e.key);
      final cure = switch (info.id) {
        PotionId.antidote => CureKind.poison,
        PotionId.burnSalve => CureKind.burn,
        PotionId.clearEye => CureKind.dazzle,
        PotionId.thaw => CureKind.freeze,
        _ => null,
      };
      // 직업 마나 물약 (각성 뒤) — 전투 자동 마시기 MP 기준
      final jobMana = switch (info.id) {
        PotionId.jobManaSmall => 0.2,
        PotionId.jobMana => 0.4,
        _ => 0.0,
      };
      if (jobMana > 0) {
        if (_jobs.awakened) {
          out.add(BattlePotion(key: 'alc:${e.key}', name: potionName(e.key), count: e.value, jobMpRatio: jobMana * m));
        }
        continue;
      }
      if (cure == null && info.hpRatio <= 0) continue;
      out.add(BattlePotion(
          key: 'alc:${e.key}',
          name: potionName(e.key),
          count: e.value,
          hpRatio: info.hpRatio * m,
          cure: cure));
    }
    if (_jobs.awakened) {
      for (final item in const [ShopItem.jobManaSmall, ShopItem.jobMana]) {
        final n = bagCount(item);
        if (n > 0) {
          out.add(BattlePotion(
              key: 'shop:${item.name}',
              name: TownRules.info(item).name,
              count: n,
              jobMpRatio: TownRules.info(item).jobMpRatio));
        }
      }
    }
    return out;
  }

  /// 전투에서 마신 물약을 가방에서 뺀다 (한 번만)
  Future<void> _consumeBattlePotions(Battle battle) async {
    if (battle.potionsUsed.isEmpty || _consumed[battle] == true) return;
    _consumed[battle] = true;
    await _consumePotionKeys(battle.potionsUsed);
  }

  /// 마신 물약을 가방에서 뺀다 (키 → 개수). 턴제 잿빛 틈도 같이 씀
  Future<void> _consumePotionKeys(Map<String, int> potionsUsed) async {
    if (potionsUsed.isEmpty) return;
    var a = _alc;
    final used = <String>[];
    potionsUsed.forEach((key, n) {
      // 엘리엘의 별빛 플라스크 → 가끔 병이 남음 (한 병마다)
      var spent = 0;
      for (var i = 0; i < n; i++) {
        if (!_bottleKept) spent++;
      }
      if (key.startsWith('shop:')) {
        for (var i = 0; i < spent; i++) {
          used.add(key.substring(5));
        }
      } else if (key.startsWith('alc:') && spent > 0) {
        a = a.add(key.substring(4), -spent);
      }
    });
    if (used.isNotEmpty) {
      final today = await _todayRecord();
      await _save(today.copyWith(itemsUsed: [...today.itemsUsed, ...used]));
    }
    await _saveAlc(a);
  }

  Future<String?> drinkPotion(String key) =>
      _serial(() async {
    drinkNote = null;
    if (_alc.count(key) <= 0) return '가방에 없어요';
    final now = _clock();
    final buffs = [for (final b in _alc.buffs) if (_buffActive(b, now)) b];
    var a = _alc.copyWith(buffs: buffs);
    if (key.startsWith('?:')) {
      final e = AlchemyRules.suspiciousEffect(_putOf(key));
      if (e.stat == null) {
        await refreshVitals();
        _vitals = _vitals.copyWith(
            hp: math.min(maxHp, hp + (maxHp * e.amount / 100).round()),
            lastMaxHp: maxHp);
        await _saveVitals();
      } else {
        a = a.copyWith(buffs: [
          for (final b in a.buffs)
            if (!b.key.startsWith('?:')) b,
          ActiveBuff(
              key: '?:${e.stat!.name}',
              until: now.add(AlchemyRules.suspiciousDuration),
              amount: e.amount),
        ]);
      }
      a = a.add(key, -1).copyWith(knownSuspicious: {
        ...a.knownSuspicious,
        key,
      }.toList());
      await _saveAlc(a);
      return null;
    }
    final info = _infoOf(key);
    if (info == null) return '알 수 없는 물약이에요';
    // #565 정령과 헤어진 뒤 정령 물약은 펫 간식 — 마시지 않고 펫에게 준다
    if (info.id == PotionId.spiritPotion && farewellDone) return '펫에게 주는 간식이에요';
    if (AlchemyRules.isPetTreat(info.id)) return '펫에게 주는 간식이에요';
    final m = _qualityMult(key);
    Duration dur(Duration d) => Duration(seconds: (d.inSeconds * m).round());
    final battles = (info.battles * m).round();
    ActiveBuff? next;
    switch (info.kind) {
      case PotionKind.heal:
        await refreshVitals();
        if (hp >= maxHp) return '이미 가득해요';
        _vitals = _vitals.copyWith(
            hp: math.min(maxHp, hp + (maxHp * info.hpRatio * m).round()),
            lastMaxHp: maxHp);
        await _saveVitals();
      case PotionKind.mana:
        await refreshVitals();
        if (mp >= mpMax) return '이미 가득해요';
        _vitals = _vitals.copyWith(
            mp: math.min(mpMax, mp + (mpMax * info.mpRatio * m).round()));
        await _saveVitals();
      case PotionKind.care:
        return '전투 중에만 마실 수 있어요';
      case PotionKind.buff:
        // 그 능력치에 비례 (레벨이 오를수록 커짐)
        final base = info.stat == null ? AlchemyRules.buffStat : AlchemyRules.buffAmount(shownStats.of(info.stat!));
        next = ActiveBuff(
            key: info.id.name,
            until: now.add(const Duration(days: 30)),
            battles: battles,
            amount: (base * m).round());
      case PotionKind.resist:
        next = ActiveBuff(
            key: info.id.name,
            until: now.add(const Duration(days: 30)),
            battles: battles,
            amount: (AlchemyRules.resistCut * 100 * m).round());
      case PotionKind.weapon:
        next = ActiveBuff(
            key: info.id.name,
            until: now.add(const Duration(days: 30)),
            battles: battles);
      case PotionKind.special:
        switch (info.id) {
          case PotionId.plenty:
            next = ActiveBuff(
                key: 'plenty', until: now.add(dur(info.duration)));
          case PotionId.steps:
            final today = await _todayRecord();
            next = ActiveBuff(
              key: info.id.name,
              until: DateTime(now.year, now.month, now.day + 1),
              day: today.dayKey,
              stepsFrom: today.steps,
              stepsCap: (info.steps * m).round(),
              amount: TownRules.gaugeBonusOn(today),
            );
          case PotionId.callMonsters || PotionId.callModified:
            final day = player.today?.dayKey ?? '';
            final already = a.calledDays[info.id.name] == day;
            // 11-11 A3: 유인 물약은 하루 1번만 부르고, 채집 자리 1.5배는 마실 때마다 다시
            if (already && info.id != PotionId.callMonsters) {
              return '오늘은 이미 불렀어요';
            }
            if (already) {
              drinkNote = '오늘은 이미 불렀어요. 채집 자리만 늘었어요.';
            } else {
              final center = _lastFix?.point;
              if (center == null) return '위치를 켜 주세요';
              a = a.copyWith(
                calledDays: {...a.calledDays, info.id.name: day},
                called: [
                  for (final c in a.called)
                    if (c.id.startsWith(day)) c,
                  ..._callSpawns(center, day, info.id == PotionId.callModified,
                      a.called.length),
                ],
              );
            }
            // 유인 물약: 30분 동안 채집 자리 1.5배
            if (info.id == PotionId.callMonsters) {
              next = ActiveBuff(
                  key: info.id.name, until: now.add(dur(info.duration)));
            }
          default:
            return '지금은 마실 수 없어요';
        }
    }
    if (next != null) {
      // 같은 종류는 새 물약으로 바뀐다
      final slot = info.slot;
      a = a.copyWith(buffs: [
        for (final b in a.buffs)
          if (_slotOf(b) != slot) b,
        next,
      ]);
      _spotsKey = null; // 유인 물약이면 채집 자리를 다시 만든다
    }
    // 엘리엘의 별빛 플라스크 → 가끔 병이 남음
    await _saveAlc(_bottleKept ? a : a.add(key, -1));
    return null;
  });

  /// 물약 효과가 아직 남았는지 (전투 수 · 걸음 · 시간)
  bool _buffActive(ActiveBuff b, [DateTime? at]) {
    if (b.battles != null) return b.battles! > 0;
    if (b.stepsCap != null) {
      final today = player.today;
      if (today == null || b.day != today.dayKey) return false;
      return today.steps - (b.stepsFrom ?? 0) < b.stepsCap!;
    }
    return b.until.isAfter(at ?? _clock());
  }

  /// 걸린 물약의 종류 (수상한 물약은 따로)
  PotionSlot? _slotOf(ActiveBuff b) {
    final id = AlchemyRules.byName(b.key);
    return id == null ? null : AlchemyRules.info(id).slot;
  }

  /// 전투·속성 물약은 전투가 끝날 때마다 남은 횟수가 하나 준다
  Future<void> _spendBattleBuffs() async {
    if (!_alc.buffs.any((b) => b.battles != null)) return;
    await _saveAlc(_alc.copyWith(buffs: [
      for (final b in _alc.buffs)
        if (b.battles == null)
          b
        else if (b.battles! > 1)
          b.withBattles(b.battles! - 1),
    ]));
  }

  /// 걸음 물약 효과 설명 (남은 전투 · 걸음 · 시간)
  String buffLeftLabel(ActiveBuff b) {
    if (b.battles != null) return '전투 ${b.battles}번 남음';
    if (b.stepsCap != null) {
      final walked = (player.today?.steps ?? 0) - (b.stepsFrom ?? 0);
      return '${comma(math.max(0, b.stepsCap! - walked))}보 남음';
    }
    final left = b.until.difference(_clock()).inMinutes;
    return '${math.max(1, left)}분 남음';
  }

  /// 걸린 물약의 이름 (수상한 물약은 스탯)
  String buffName(ActiveBuff b) {
    if (b.key.startsWith('?:')) return '수상한 물약';
    final id = AlchemyRules.byName(b.key);
    return id == null ? b.key : AlchemyRules.info(id).name;
  }

  /// 공격 속성 물약의 속성 (없으면 null)
  Element? get weaponPotionElement {
    for (final b in activeBuffs) {
      final id = AlchemyRules.byName(b.key);
      if (id == null) continue;
      final info = AlchemyRules.info(id);
      if (info.kind == PotionKind.weapon) return info.element;
    }
    return null;
  }

  /// 유인 물약이 걸려 있는지 (채집 자리 1.5배)
  bool get lureActive => activeBuffs.any((b) => b.key == PotionId.callMonsters.name);

  List<CalledSpawn> _callSpawns(
      GeoPoint center, String day, bool modified, int start) {
    final n = modified ? AlchemyRules.callModCount : AlchemyRules.callCount;
    final out = <CalledSpawn>[];
    for (var i = 0; i < n; i++) {
      final r = AlchemyRules.callRadiusM * math.sqrt(_random.nextDouble());
      final t = _random.nextDouble() * 2 * math.pi;
      final lat = center.lat + r * math.cos(t) / 111320.0;
      final lng = center.lng +
          r * math.sin(t) / (111320.0 * math.cos(center.lat * math.pi / 180));
      final monster = FieldMonsterRules.pickCommon(
          _random.nextDouble(), _random.nextDouble(),
          night: FieldMonsterRules.isNight(_clock()));
      final mods = <String>[];
      if (modified) {
        final grade = _random.nextDouble() < AlchemyRules.callModRareChance
            ? ModGrade.rare
            : ModGrade.common;
        mods.add(ModifierRules.pick(grade, monster, _random).name);
      }
      out.add(CalledSpawn(
          id: '$day#call${start + i}',
          monster: monster.name,
          lat: lat,
          lng: lng,
          mods: mods));
    }
    return out;
  }

  /// 부르는 물약으로 나온 오늘의 몬스터
  List<FieldSpawn> get calledSpawns {
    final day = player.today?.dayKey ?? '';
    return [
      for (final c in _alc.called)
        if (c.id.startsWith(day))
          if (Monsters.byName(c.monster) case final m?)
            FieldSpawn(
              id: c.id,
              monster: m,
              point: GeoPoint(c.lat, c.lng),
              modifiers: [
                for (final n in c.mods)
                  if (ModifierRules.byName(n) case final x?) x,
              ],
            ),
    ];
  }

  /// 지금 걸린 버프·저항
  List<ActiveBuff> get activeBuffs =>
      [for (final b in _alc.buffs) if (_buffActive(b)) b];

  /// 물약 버프로 더해지는 스탯
  Stats get buffStats {
    var st = Stats.zero;
    for (final b in activeBuffs) {
      final name = b.key.startsWith('?:') ? b.key.substring(2) : null;
      final id = name == null ? AlchemyRules.byName(b.key) : null;
      final kind = name != null
          ? StatKindInfo.parse(name)
          : (id == null ? null : AlchemyRules.info(id).stat);
      if (kind == null) continue;
      st = st + Stats.zero.withValue(kind, b.amount);
    }
    return st;
  }

  Map<Element, double> get activeResists => {
        for (final b in activeBuffs)
          if (AlchemyRules.byName(b.key) case final id?)
            if (AlchemyRules.info(id).kind == PotionKind.resist)
              if (AlchemyRules.info(id).element case final el?) el: b.amount / 100,
      };

  bool get plentyActive => activeBuffs.any((b) => b.key == 'plenty');

  // ───────────── 공방 변환

  /// 변환대에서 진행 중인 것 (없으면 null)
  ConvertJob? get convertJob => _alc.convert;

  bool get convertReady {
    final j = _alc.convert;
    return j != null && !_clock().isBefore(j.readyAt);
  }


  /// 변환할 수 있는지 (금화·재료·마석·물약, 시간이 드는 변환은 변환대가 비어야 한다)
  bool canConvert(ConvertPlan p) {
    if (p.minutes > 0 && _alc.convert != null) return false;
    if (player.gold < p.gold || player.manaStones < p.giveManaStones) return false;
    for (final e in p.give.entries) {
      if (player.materialCount(e.key) < e.value) return false;
    }
    if (p.givePotion != null && _alc.count(p.givePotion!) <= 0) return false;
    return true;
  }

  /// 변환을 시작한다. 분해는 바로 끝난다.
  Future<bool> startConvert(ConvertPlan p) =>
      _serial(() async {
    if (!canConvert(p)) return false;
    final today = await _todayRecord();
    await _save(today.copyWith(
      spends: DailyRecord.addCounts(today.spends, {
        for (final e in p.give.entries) e.key.name: e.value,
        if (p.gold > 0) Wallet.gold: p.gold,
        if (p.giveManaStones > 0) Wallet.manaStone: p.giveManaStones,
      }),
    ));
    var a = _alc;
    if (p.givePotion != null) a = a.add(p.givePotion!, -1);
    if (p.minutes == 0) {
      await _saveAlc(a);
      await _grant(0, p.getManaStones, p.get);
      // #584 바로 끝나는 재료 올리기 · 교환 · 정제도 가공 의뢰에 (분해는 아님)
      if (p.kind != ConvertKind.decompose) await _count(QuestRules.workshopProcKey);
      return true;
    }
    final now = _clock();
    final ready = now.add(Duration(minutes: p.minutes));
    await _saveAlc(a.copyWith(
      mastery: a.mastery + AlchemistRules.convertPoints,
      convert: ConvertJob(
        kind: p.kind.name,
        get: {for (final e in p.get.entries) e.key.name: e.value},
        getManaStones: p.getManaStones,
        startedAt: now,
        readyAt: ready,
      ),
    ));
    unawaited(notifier?.schedule(
        260, ready, '변환이 끝났어요', '연금술 공방 변환대에서 꺼내 가세요!'));
    await _npcUse(Npc.eliel);
    return true;
  });

  /// 다 된 변환을 꺼낸다
  Future<ConvertJob?> collectConvert() =>
      _serial(() async {
    final j = _alc.convert;
    if (j == null || !convertReady) return null;
    await _saveAlc(_alc.copyWith(clearConvert: true));
    await _grant(0, j.getManaStones, {
      for (final e in j.get.entries)
        if (Materials.byName(e.key) case final m?) m: e.value,
    });
    // #584 재료 올리기 · 교환 · 정제는 공방 가공 의뢰에 (분해는 아님)
    if (j.kind != ConvertKind.decompose.name) await _count(QuestRules.workshopProcKey);
    return j;
  });

  // ───────────── 재료 가공

  bool canProcess(ProcessRecipe r) =>
      processJob(r.smithy) == null && player.gold >= r.gold && ProcessRules.use(r, player.materials) != null;

  // ───────────── 가공에 걸리는 시간 (판마다 하나 · 재료 · 금화는 시작할 때)

  /// 그 판(대장간이면 true)에서 진행 중인 가공
  ProcessJob? processJob(bool smithy) => _alc.processJobs[smithy ? 'smithy' : 'workshop'];

  bool processReady(bool smithy) {
    final j = processJob(smithy);
    return j != null && !_clock().isBefore(j.readyAt);
  }

  /// 직업 할인 뒤 걸리는 시간 (공방 연금술사 · 대장간 대장장이 절반)
  int processMinutes(ProcessRecipe r) {
    final job = r.smithy ? JobId.blacksmith : JobId.alchemist;
    final has = _jobs.awakened && (mainJob == job || subJobs.contains(job));
    final m = ProcessRules.minutesOf(r);
    return has ? (m * (1 - ProcessRules.jobTime)).round() : m;
  }

  /// 바로 완료가 보이는 가공 (30분 이상 · 1분 넘게 남음)
  bool canRushProcess(bool smithy) {
    final j = processJob(smithy);
    if (j == null) return false;
    final total = j.readyAt.difference(j.startedAt);
    final left = j.readyAt.difference(_clock());
    return total.inMinutes >= ProcessRules.rushFromMinutes && left >= const Duration(minutes: 1);
  }

  /// 오늘 「바로」 광고를 더 볼 수 있는 횟수 (하루 5번 · 자정에 다시)
  int get processRushAdsLeft {
    final today = DailyRecord.dayKeyOf(_clock());
    final used = _alc.rushAdDay == today ? _alc.rushAds : 0;
    return math.max(0, ProcessRules.rushAdsPerDay - used);
  }

  /// 광고로 바로 완료 (가공마다 한 번 → 하루 5번)
  bool canRushProcessByAd(bool smithy) => adsReady && canRushProcess(smithy) && processRushAdsLeft > 0;

  /// 하위 재료를 상위 재료로 바꾼다 — 시간이 걸림 (재료 · 금화는 지금 빠짐)
  Future<bool> process(ProcessRecipe r) =>
      _serial(() async {
    if (processJob(r.smithy) != null) return false;
    final use = ProcessRules.use(r, player.materials);
    if (use == null || player.gold < r.gold) return false;
    final today = await _todayRecord();
    await _save(today.copyWith(
      spends: DailyRecord.addCounts(today.spends, {
        for (final e in use.entries) e.key.name: e.value,
        if (r.gold > 0) Wallet.gold: r.gold,
      }),
    ));
    final now = _clock();
    final ready = now.add(Duration(minutes: processMinutes(r)));
    await _saveAlc(_alc.copyWith(processJobs: {
      ..._alc.processJobs,
      ProcessRules.bench(r): ProcessJob(recipe: r.id, output: r.output.name, count: r.count, startedAt: now, readyAt: ready),
    }));
    unawaited(notifier?.schedule(r.smithy ? 262 : 261, ready, '가공이 끝났어요',
        '${r.smithy ? '대장간' : '연금술 공방'}에서 ${Materials.info(r.output).name}${josa(Materials.info(r.output).name, '을/를').substring(Materials.info(r.output).name.length)} 꺼내 가세요!'));
    _notify();
    return true;
  });

  /// 다 된 가공을 꺼낸다 (가방에 들어가는 만큼, 남으면 우편함)
  Future<ProcessJob?> collectProcess(bool smithy) =>
      _serial(() async {
    final j = processJob(smithy);
    if (j == null || !processReady(smithy)) return null;
    await _saveAlc(_alc.copyWith(processJobs: {..._alc.processJobs}..remove(smithy ? 'smithy' : 'workshop')));
    // 만든 재료도 가방에 들어가는 만큼만 (남으면 우편함)
    await _admitBag({j.output: j.count});
    // #584 가공 의뢰: 다 된 것을 받은 때 한 번 (바로 완료도 여기서)
    await _count(smithy ? QuestRules.smithyProcKey : QuestRules.workshopProcKey);
    _notify();
    return j;
  });

  /// 바로 완료 (마석 1개 또는 광고 —: 광고는 하루 5번)
  Future<bool> rushProcess(bool smithy, {bool byAd = false}) async {
    if (byAd && (!canRushProcessByAd(smithy) || !await _watchAd('process_rush'))) return false;
    return _serial(() async {
      final j = processJob(smithy);
      if (j == null || !canRushProcess(smithy)) return false;
      if (!byAd) {
        if (player.manaStones < ProcessRules.rushStones) return false;
        final today = await _todayRecord();
        await _save(today.copyWith(
            spends: DailyRecord.addCounts(today.spends, {Wallet.manaStone: ProcessRules.rushStones})));
      }
      final today = DailyRecord.dayKeyOf(_clock());
      await _saveAlc(_alc.copyWith(
        processJobs: {
          ..._alc.processJobs,
          smithy ? 'smithy' : 'workshop': j.done(_clock(), ad: byAd),
        },
        // 본 광고는 오늘 횟수에 (자정이 지나면 다시 0부터)
        rushAdDay: byAd ? today : null,
        rushAds: byAd ? (_alc.rushAdDay == today ? _alc.rushAds : 0) + 1 : null,
      ));
      unawaited(notifier?.cancel(smithy ? 262 : 261));
      _notify();
      return true;
    });
  }

  /// 공방 물약을 버린다
  /// 공방 물약을 잡화상에 판다 (넣은 재료 파는 값보다 조금 더, 좋음 · 최상은 더)
  Future<bool> sellPotion(String key, int n) => _serial(() async {
        final each = PotionPriceRules.sellKey(key);
        if (each <= 0 || n <= 0 || _alc.count(key) < n) return false;
        await _saveAlc(_alc.add(key, -n));
        final today = await _todayRecord();
        await _save(today.copyWith(
            gains: DailyRecord.addCounts(
                today.gains, {Wallet.gold: await _jobSellGold(_abacus(tradeGold(n * each)), potion: true)})));
        await _shopTraded();
        await _npcUse(Npc.mina);
        await gainMastery(Mastery.trade, MasteryRules.tradeOnce);
        return true;
      });

  Future<bool> discardPotion(String key, int n) async {
    if (_alc.count(key) < n || n <= 0) return false;
    await _saveAlc(_alc.add(key, -n));
    return true;
  }

  /// 자동 마시기 설정
  Future<void> setAutoUse({int? hpPercent, bool? cure, int? mpPercent}) async =>
      _saveAlc(_alc.copyWith(autoHp: hpPercent, autoCure: cure, autoMp: mpPercent));
}
