part of '../app_controller.dart';

/// 정령 이별·펫·정령 편지 ([AppController] 에서 나눔. 상태 칸은 본체에 있다)
extension PetsOps on AppController {

  PetState get pets => _pets;

  /// 정령이 떠났는지 (Lv.11)
  bool get farewellDone => _pets.farewellDone;

  /// 가방 · 부화장 · 거래소에 보이는 알 (정령과 이별하기 전 숨은 알은 아무 데도 안 보임)
  List<PetEgg> get bagEggs => _pets.farewellDone ? _pets.eggs : const [];

  /// 데리고 다니는 펫 (정령이 떠나기 전에는 null)
  /// 훈련장에서 훈련 중인 펫은 동행·던전에 안 나온다
  Pet? get companionPet => _pets.farewellDone &&
          !petInTraining(_pets.companion)
      ? _pets.companionPet
      : null;

  /// 빛 조각에서 태어난 첫 펫 . 이 펫만 말을 한다
  Pet? get firstPet {
    final uid = _pets.firstPet;
    return uid == null ? null : _pets.byUid(uid);
  }

  /// 말풍선·배지에 나오는 펫: 첫 펫, 없으면 데리고 다니는 펫 (예전 이별 뒤 아직 컷신 전)
  Pet? get voicePet => firstPet ?? companionPet;

  /// 말풍선·원정에 나오는 동료 이름 (정령 또는 첫 펫)
  String get companionName => voicePet?.name ?? _profile.spiritName;

  /// 처음 함께한 정령 이름 (떠난 뒤 프로필·기록에)
  String get firstSpiritName => _pets.firstSpiritName ?? _profile.spiritName;

  Future<void> _savePets(PetState p) async {
    _pets = p;
    await _saveJson(AppController._petsKey, p.toJson());
    _notify();
  }

  /// 이별 컷신·첫 펫을 보여 줄 때인지: Lv.11 이상, 아직 첫 펫이 없음.
  /// 정령이 아직 함께면 정령 원정이 끝난 뒤에. 예전 이별을 이미 본 계정도 한 번.
  bool get farewellPending =>
      _pets.firstPet == null &&
      player.level.level >= PetRules.farewellLevel &&
      (_pets.farewellDone || _vitals.expeditions.isEmpty);

  /// 첫 펫 종류: 숨은 속성 점수(mainElement) — 바람 까마귀 · 어둠 검은 고양이 ·
  /// 독 두꺼비 · 빛 부엉이 · 불 꼬마 도마뱀, 그 밖이거나 없으면 호문쿨루스
  PetSpecies get firstPetSpecies => PetRules.firstPetFrom(elementScores,
      alchemyTop: alchemyIsTop);

  /// 큰 숙련도 중 연금술이 1등인지 (첫 펫·알 호문쿨루스)
  bool get alchemyIsTop => _topMastery() == Mastery.alchemy;

  /// 기운 공명: 펫 속성 = 내 주 속성
  bool petResonant(Pet p) => PetRules.resonant(p.species, mainElement);

  /// 원정 보내기 창 「잘 맞아요」: 그 목표에 특기가 맞는 펫 · 공명 펫.
  /// 물가 → 두꺼비 · 밤 → 검은 고양이 · 먼 목표 → 까마귀 · 강한 몬스터 → 부엉이 ·
  /// 먼 원정·기력이 많이 드는 원정 → 꼬마 도마뱀. 호문쿨루스는 표시 없이 무난
  bool petSuits(Pet p, FieldSpawn spawn) {
    if (petResonant(p)) return true;
    final route = routeFor(spawn);
    final from = _lastFix?.point;
    final dist = route?.lengthM ?? (from == null ? 0.0 : from.distanceTo(spawn.point));
    final far = dist >= PetRules.farM;
    return switch (p.species) {
      PetSpecies.toad => _waterside(route),
      PetSpecies.blackCat => FieldMonsterRules.isNight(_clock()),
      PetSpecies.crow => far,
      PetSpecies.owl => spawn.modifiers.isNotEmpty,
      PetSpecies.lizard =>
        far || VitalRules.expeditionCost(dist) >= PetRules.costlyMp,
      PetSpecies.homunculus => false,
      // 희귀 펫
      PetSpecies.kelpie => _waterside(route),
      PetSpecies.griffin => far,
      PetSpecies.drake =>
        far || VitalRules.expeditionCost(dist) >= PetRules.costlyMp,
      PetSpecies.direwolf =>
        spawn.modifiers.isNotEmpty || Monsters.info(spawn.monster).isBoss,
      PetSpecies.mimic || PetSpecies.golem => false,
      // 영웅 펫
      PetSpecies.wolf || PetSpecies.stag => far,
      PetSpecies.whale => _waterside(route) ||
          VitalRules.expeditionCost(dist) >= PetRules.costlyMp,
      PetSpecies.panther => FieldMonsterRules.isNight(_clock()),
      PetSpecies.phoenix || PetSpecies.turtle =>
        spawn.modifiers.isNotEmpty || Monsters.info(spawn.monster).isBoss,
      // 전설 펫
      PetSpecies.pegasus || PetSpecies.unicorn => far,
      PetSpecies.leviathan => _waterside(route) ||
          VitalRules.expeditionCost(dist) >= PetRules.costlyMp,
      PetSpecies.nightmare => FieldMonsterRules.isNight(_clock()),
      PetSpecies.dragon || PetSpecies.behemoth =>
        spawn.modifiers.isNotEmpty || Monsters.info(spawn.monster).isBoss,
    };
  }

  /// 친밀도 오르는 양 (공명이면 1.5배, 조련사 교감이면 더, 소수는 확률로)
  int _bondGain(Pet p, int n) {
    if (n <= 0) return n;
    var x = n.toDouble();
    if (petResonant(p)) x *= PetRules.resonanceBond;
    x *= 1 + JobRules.tamerBond * jobTrait(JobId.tamer);
    x *= lumiBond; // 루미와 단짝이면 친밀도 더 (숨김)
    final whole = x.floor();
    return whole + (_random.nextDouble() < x - whole ? 1 : 0);
  }

  /// 이별 컷신 끝: 빛 조각에서 첫 펫이 태어난다. 가방의 알은 그대로 (이때 보인다).
  /// 이미 펫이 있으면 하나 더, 동행은 새 첫 펫. 정령 저장 값은 지우지 않는다.
  Future<Pet> completeFarewell(String name) async {
    final now = _clock();
    final p = _pets;
    final existing = firstPet;
    if (existing != null) return existing;
    final species = firstPetSpecies;
    final pet = Pet(
      uid: 'pet${p.nextId}',
      species: species,
      name: name.trim().isEmpty ? PetRules.info(species).name : name.trim(),
      bornAt: now,
    );
    final first = !p.farewellDone;
    // 숨은 알이 보이게 되는 순간 — 가방에 자리가 없으면 우편함으로 (「21 / 20」이 되지 않게)
    var eggs = p.eggs;
    if (first) {
      final loose = [for (final e in eggs) if (e.incubatedAt == null) e];
      final room = math.max(0, bagFree);
      if (loose.length > room) {
        final out = loose.sublist(room);
        final gifts = <String, int>{};
        for (final e in out) {
          gifts[e.grade.key] = (gifts[e.grade.key] ?? 0) + 1;
        }
        eggs = [for (final e in eggs) if (!out.contains(e)) e];
        await _mailBagRest(gifts, title: '정령이 남긴 알');
        _bagMailed = math.max(0, _bagMailed - gifts.length);
        _eggMailed = true;
      }
    }
    await _savePets(p.copyWith(
      eggs: eggs,
      pets: [...p.pets, pet],
      companion: pet.uid,
      firstPet: pet.uid,
      nextId: p.nextId + 1,
      farewellAt: first ? now : null,
      firstSpiritName: first ? _profile.spiritName : null,
      firstSpiritKind: first ? _profile.spiritKind.name : null,
      // 태어난 뒤 걸음부터 센다
      stepsDay: first ? player.today?.dayKey : null,
      stepsCounted: first ? player.today?.steps ?? 0 : null,
      // 이별 전에 이미 지나간 날의 편지는 보내지 않는다
      skippedLetters: first
          ? [
              for (final l in PetRules.letters)
                if (_letterDue(l)) l.id,
            ]
          : null,
    ));
    // Lv.12 이상이면 이별 뒤 바로 잿빛 틈 한마디
    _checkAct2();
    return pet;
  }

  /// 기록 탭 「○○와의 추억」: 처음 만난 날 · 함께한 날 수 · 함께 잡은 몬스터 수.
  /// 정령이 떠나기 전에는 null
  ({DateTime met, int days, int monsters})? get spiritMemory {
    final at = _pets.farewellAt;
    if (at == null || _history.isEmpty) return null;
    final met = _history.first.date;
    final end = DateTime(at.year, at.month, at.day);
    var monsters = 0;
    for (final d in _history) {
      if (d.date.isAfter(end)) break;
      monsters += d.huntCounts.isNotEmpty
          ? d.huntCounts.values.fold<int>(0, (a, b) => a + b)
          : d.purifiedMonsterIds.length;
    }
    final days =
        end.difference(DateTime(met.year, met.month, met.day)).inDays + 1;
    return (met: met, days: math.max(1, days), monsters: monsters);
  }

  /// 알을 얻는 순간 등급을 정한다 (Lv 조건 · 안 나오면 오르는 확률은 예전 부화 때 값 그대로).
  /// 돌려주는 PetState 에는 안 나온 횟수가 반영돼 있다
  (EggGrade, PetState) _rollEgg(PetState p) {
    final heroOn = player.level.level >= PetRules.heroLevel;
    final legendOn = player.level.level >= PetRules.legendLevel;
    final g = PetRules.rollEggGrade(_random,
        heroChance: heroOn ? PetRules.heroChance(p.heroMiss) : 0,
        legendChance: legendOn ? PetRules.legendChance(p.legendMiss) : 0);
    final legend = g == EggGrade.legend;
    final hero = g == EggGrade.hero;
    return (
      g,
      p.copyWith(
        heroMiss: hero ? 0 : (heroOn && !legend ? p.heroMiss + 1 : p.heroMiss),
        legendMiss: legend ? 0 : (legendOn ? p.legendMiss + 1 : p.legendMiss),
      )
    );
  }

  /// 확률로 알 하나 (Lv.11 전에는 한 번만, 정령이 떠난 뒤에는 [chance])
  Future<bool> _maybeEgg(double chance, String source) async {
    // 정령이 떠난 뒤 사냥 · 던전 알은 하루 1개까지 — 한도에 닿으면 굴리지 않음
    final hunt = _pets.farewellDone && (source == 'field' || source == 'dungeon');
    if (hunt && (player.today?.counters[PetRules.huntEggKey] ?? 0) >= PetRules.huntEggsPerDay) return false;
    if (_random.nextDouble() >= chance) return false;
    if (hunt) {
      final t = await _todayRecord();
      await _save(t.copyWith(counters: DailyRecord.addCounts(t.counters, {PetRules.huntEggKey: 1})));
    }
    final (grade, rolled) = _rollEgg(_pets);
    // 이별 전 숨은 알은 결과 창 · 띠에도 안 보임 (이별 장면에서 처음)
    if (_pets.farewellDone) _battleEgg = grade;
    // 정령이 떠난 뒤 가방이 가득하면 다른 아이템처럼 우편함으로.
    // 떠나기 전 숨은 알은 그대로 (보이지 않아서)
    if (_pets.farewellDone && bagFree <= 0) {
      await _savePets(rolled.copyWith(firstEggFound: true));
      await _bagOverflowTo({grade.key: 1});
      return true;
    }
    final p = rolled;
    await _savePets(p.copyWith(
      eggs: [...p.eggs, PetEgg(id: 'egg${p.nextId}', source: source, element: mainElement?.name, grade: grade)],
      firstEggFound: true,
      nextId: p.nextId + 1,
    ));
    _newEgg = _pets.farewellDone;
    return true;
  }

  /// 방금 끝난 전투(필드 · 던전 · 잿빛 분신)에서 얻은 알 등급. 결과 창이 보여 주면
  /// 위쪽 띠 · 알 창은 띄우지 않는다 (한 번 쓰고 비움)
  EggGrade? takeBattleEgg() {
    final g = _battleEgg;
    _battleEgg = null;
    if (g != null) _newEgg = false;
    return g;
  }


  /// 가방이 가득해 의뢰 알을 우편함에 넣었는지 (띠 한 번)
  bool takeEggMailed() {
    final v = _eggMailed;
    _eggMailed = false;
    return v;
  }

  Future<void> _rollFieldEgg(ModGrade grade) async {
    if (!_pets.farewellDone) {
      if (_pets.firstEggFound || _pets.eggs.isNotEmpty) return;
      await _maybeEgg(PetRules.firstEggChance, 'field');
      return;
    }
    await _maybeEgg(PetRules.fieldEggChance(grade), 'field');
  }

  /// 방금 알을 얻었는지 (한 번 알려 주고 false)
  bool takeNewEgg() {
    final v = _newEgg;
    _newEgg = false;
    _battleEgg = null;
    return v;
  }

  /// 가장 최근에 가방에 들어온 알 (알 창 그림 · 이름)
  PetEgg? get newestEgg => _pets.eggs.isEmpty ? null : _pets.eggs.last;

  /// 알을 품는다 (정령이 떠난 뒤에만, 한 번에 하나)
  Future<bool> incubateEgg(String eggId) async {
    if (!_pets.farewellDone) return false;
    // 펫 쉼터 ★3 → 알 두 개를 함께
    if (!canIncubateMore) return false;
    if (_pets.eggs.any((e) => e.id == eggId && e.incubatedAt != null)) return false;
    final now = _clock();
    // 루미의 둥지 장식 → 알이 조금 더 빨리 깨어남 (품은 때를 앞당겨 둠)
    final at = hasLumiNest
        ? now.subtract(PetRules.hatchTime * NpcRules.nestFaster)
        : now;
    await _savePets(_pets.copyWith(eggs: [
      for (final e in _pets.eggs) e.id == eggId ? e.incubate(at) : e,
    ]));
    await _npcUse(Npc.lumi);
    unawaited(notifier?.schedule(NotifyId.hatch, at.add(PetRules.hatchTime),
        '알이 깨어나려 해요', '알 부화장에서 확인하고 이름을 지어 주세요!'));
    return true;
  }

  /// 품은 알이 다 되었는지
  bool eggReady(PetEgg e) =>
      e.incubatedAt != null &&
      !_clock().isBefore(e.incubatedAt!.add(PetRules.hatchTime));

  PetEgg? get readyEgg {
    for (final e in _pets.eggs) {
      if (eggReady(e)) return e;
    }
    return null;
  }

  int hatchManaCost(PetEgg e) => e.incubatedAt == null
      ? 0
      : PetRules.hatchManaCost(e.incubatedAt!, _clock());
  int hatchGoldCost(PetEgg e) => e.incubatedAt == null
      ? 0
      : PetRules.hatchGoldCost(e.incubatedAt!, _clock());

  /// 마석이나 금화로 바로 깨운다
  Future<bool> hatchNow(String eggId, {required bool useMana}) =>
      _serial(() async {
    PetEgg? egg;
    for (final e in _pets.eggs) {
      if (e.id == eggId) egg = e;
    }
    if (egg == null || egg.incubatedAt == null) return false;
    final cost = useMana ? hatchManaCost(egg) : hatchGoldCost(egg);
    if (useMana ? player.manaStones < cost : player.gold < cost) return false;
    if (cost > 0) {
      final today = await _todayRecord();
      await _save(today.copyWith(
          spends: DailyRecord.addCounts(today.spends,
              {useMana ? Wallet.manaStone : Wallet.gold: cost})));
    }
    final done = _clock().subtract(PetRules.hatchTime);
    await _savePets(_pets.copyWith(eggs: [
      for (final e in _pets.eggs) e.id == eggId ? e.incubate(done) : e,
    ]));
    unawaited(notifier?.cancel(NotifyId.hatch));
    await _npcUse(Npc.lumi);
    return true;
  });

  /// 광고로 남은 시간 절반 (알 하나에 한 번)
  bool canAdHalveEgg(PetEgg e) =>
      adsReady &&
      e.incubatedAt != null &&
      !e.adHalved &&
      !eggReady(e);

  Future<bool> adHalveEgg(String eggId) async {
    PetEgg? egg;
    for (final e in _pets.eggs) {
      if (e.id == eggId) egg = e;
    }
    if (egg == null || !canAdHalveEgg(egg) || !await _watchAd('egg_half')) {
      return false;
    }
    return _serial(() async {
      final now = _clock();
      var changed = false;
      final eggs = [
        for (final e in _pets.eggs)
          if (e.id == eggId && e.incubatedAt != null && !e.adHalved)
            () {
              changed = true;
              final left = e.incubatedAt!.add(PetRules.hatchTime).difference(now);
              return e.incubate(e.incubatedAt!.subtract(left ~/ 2),
                  adHalved: true);
            }()
          else
            e,
      ];
      if (!changed) return false;
      await _savePets(_pets.copyWith(eggs: eggs));
      for (final e in eggs) {
        if (e.id == eggId) {
          unawaited(notifier?.schedule(NotifyId.hatch,
              e.incubatedAt!.add(PetRules.hatchTime),
              '알이 깨어나려 해요', '알 부화장에서 확인하고 이름을 지어 주세요!'));
        }
      }
      return true;
    });
  }

  /// 펫이 가득(3마리, 넘쳐 있어도) — 알을 깨울 수 없음
  bool get petsFull => _pets.pets.length >= PetRules.maxPets;

  /// 펫이 가득일 때 알 부화장 · 가방 알 창 한 줄
  static const String petsFullLine = '펫이 가득해요 · 돌려보내면 깨울 수 있어요';

  /// 다 된 알에서 펫이 태어난다. 펫이 가득(maxPets, 넘쳐 있어도)이면 null.
  Future<Pet?> hatch(String eggId, String name, {PetSpecies? species}) async {
    final p = _pets;
    if (p.pets.length >= PetRules.maxPets) return null;
    PetEgg? egg;
    for (final e in p.eggs) {
      if (e.id == eggId) egg = e;
    }
    if (egg == null || !eggReady(egg)) return null;
    // 등급은 얻을 때 정했다 — 그 등급 안에서 종류만
    final s = species ??
        PetRules.speciesOfGrade(_random, egg.grade,
            element: ElementRules.parse(egg.element), alchemyTop: alchemyIsTop);
    final legend = PetRules.isLegend(s);
    final hero = PetRules.isHero(s) || legend;
    final pet = Pet(
      uid: 'pet${p.nextId}',
      species: s,
      // 영웅 펫은 정해진 이름으로 (펫 탭에서 바꿀 수 있음)
      // 마을 사람 이름(리안 등)은 펫 이름으로 쓰지 않는다
      name: hero
          ? PetRules.heroName(s)
          : name.trim().isEmpty || npcNameReserved(name)
              ? PetRules.info(s).name
              : name.trim(),
      bornAt: _clock(),
    );
    await _savePets(p.copyWith(
      eggs: [for (final e in p.eggs) if (e.id != eggId) e],
      pets: [...p.pets, pet],
      nextId: p.nextId + 1,
    ));
    await _npcTally(NpcTally.hatch);
    return pet;
  }

  /// 조련사 → 펫 성장, 문지기의 후계자 → 첫 펫 성장 (숨김)
  int _petGrowth(String uid, int exp) {
    if (exp <= 0) return exp;
    var f = 1 + JobRules.tamerGrowth * jobTrait(JobId.tamer);
    if (uid == _pets.firstPet) {
      f += JobRules.gateHeirGrowth * jobTrait(JobId.gateHeir);
    }
    return (exp * f).round();
  }

  /// 펫 경험치·친밀도를 더한다
  Future<void> _givePetExp(String uid, int exp, {int bond = 0}) async {
    final pet = _pets.byUid(uid);
    if (pet == null) return;
    await _savePets(_pets.replace(pet.copyWith(
      exp: pet.exp + _petGrowth(uid, exp),
      bond: math.min(PetRules.maxBond, pet.bond + _bondGain(pet, bond)),
    )));
  }

  /// 동행 펫이 함께 걸은 걸음 (100보마다 경험치 1)
  Future<void> _petSteps() async {
    final pet = companionPet;
    final today = player.today;
    if (pet == null || today == null) return;
    final day = today.dayKey;
    final counted = _pets.stepsDay == day ? _pets.stepsCounted : 0;
    // 승객 모드: 차 안의 걸음은 펫 경험치에 세지 않는다
    if (passengerMode) {
      await _savePets(_pets.copyWith(
          stepsDay: day, stepsCounted: math.max(counted, today.steps)));
      return;
    }
    final gained = (today.steps - counted) ~/ 100;
    if (gained <= 0) {
      if (_pets.stepsDay != day) {
        await _savePets(_pets.copyWith(stepsDay: day, stepsCounted: 0));
      }
      return;
    }
    // 함께 달리기 → 잠시 동안 걸음 경험치 두 배 + 조금 더 친해짐 (숨김)
    final run = skillTimedOn(JobSkill.runTogether);
    var exp = _petGrowth(pet.uid, gained * PetRules.expPer100Steps);
    var bond = pet.bond;
    if (run) {
      exp = (exp * (1 + JobRules.runTogether * skillPower(JobSkill.runTogether)))
          .round();
      bond = math.min(PetRules.maxBond, bond + gained ~/ 5);
    }
    await _savePets(_pets
        .replace(pet.copyWith(exp: pet.exp + exp, bond: bond))
        .copyWith(stepsDay: day, stepsCounted: counted + gained * 100));
  }

  /// 주간 의뢰를 모두 끝낸 주 2번마다 알 하나 (정령이 떠난 뒤)
  Future<void> _checkBoardEggs() async {
    final at = _pets.farewellAt;
    if (at == null || _history.isEmpty) return;
    final perWeek = BoardRules.weekly(const []).length;
    final done = <String, int>{};
    for (var i = 0; i < _history.length; i++) {
      final r = _history[i];
      if (r.date.isBefore(DateTime(at.year, at.month, at.day))) continue;
      final n = BoardRules.weeklyCompletedOn(_history, i);
      if (n <= 0) continue;
      final w = TownRules.weekStart(r.date).toIso8601String().substring(0, 10);
      done[w] = (done[w] ?? 0) + n;
    }
    final fullWeeks = [
      for (final e in done.entries)
        if (e.value >= perWeek) e.key,
    ]..sort();
    final due = fullWeeks.length ~/ PetRules.boardEggEveryWeeks;
    final given = _pets.boardEggWeeks.length;
    if (due <= given) return;
    var p = _pets;
    // 의뢰 보상 알은 가방이 가득하면 우편함에 (등급은 얻는 순간)
    var free = bagFree;
    final mailed = <String, int>{};
    var bagged = 0;
    for (var k = given; k < due; k++) {
      final week = fullWeeks[(k + 1) * 2 - 1];
      final (grade, rolled) = _rollEgg(p);
      p = rolled.copyWith(boardEggWeeks: [...rolled.boardEggWeeks, week]);
      if (free <= 0) {
        mailed[grade.key] = (mailed[grade.key] ?? 0) + 1;
        continue;
      }
      free--;
      bagged++;
      p = p.copyWith(
        eggs: [...p.eggs, PetEgg(id: 'egg${p.nextId}', source: 'board', element: mainElement?.name, grade: grade)],
        nextId: p.nextId + 1,
      );
    }
    await _savePets(p);
    if (mailed.isNotEmpty) {
      await _mailBagRest(mailed, title: '주간 의뢰 보상 알');
      // 띠는 알 전용 문구로 (일반 「우편함에 맡겨 뒀어요」 띠는 세지 않음)
      _bagMailed = math.max(0, _bagMailed - mailed.length);
      _eggMailed = true;
    }
    // 가방에 들어간 알이 있을 때만 「알을 얻었어요!」
    if (bagged > 0) _newEgg = _pets.farewellDone;
    _notify();
  }

  /// 데리고 다닐 펫을 고른다
  Future<void> setCompanion(String uid) async {
    if (_pets.byUid(uid) == null || petInTraining(uid)) return;
    await _savePets(_pets.copyWith(companion: uid));
  }

  /// 동행 그만두기 (펫 없이 다님)
  Future<void> stopCompanion() async {
    if (_pets.companion == null) return;
    await _savePets(PetState.fromJson({..._pets.toJson(), 'companion': null}));
  }

  /// 펫 이름을 바꾼다 (무료)
  /// 이름을 바꿨으면 true. 마을 사람 이름(리안 등)은 쓸 수 없다
  Future<bool> renamePet(String uid, String name) async {
    final pet = _pets.byUid(uid);
    if (pet == null || name.trim().isEmpty || npcNameReserved(name) || NameRules.banned(name)) return false;
    await _savePets(_pets.replace(pet.copyWith(name: name.trim())));
    return true;
  }

  /// 마을 사람 이름인지 (각성자·펫 이름으로 못 씀)
  bool npcNameReserved(String name) =>
      VillageRules.npcs.any((n) => n.name == name.trim());

  /// 재료를 먹이로 준다 (일반 +3, 귀한 +15, 친밀도 +1)
  Future<bool> feedMaterial(String uid, MaterialId m) =>
      _serial(() async {
    final pet = _pets.byUid(uid);
    if (pet == null || player.materialCount(m) <= 0) return false;
    final today = await _todayRecord();
    await _save(today.copyWith(
        spends: DailyRecord.addCounts(today.spends, {m.name: 1})));
    final base =
        Materials.info(m).rare ? PetRules.expRareFood : PetRules.expCommonFood;
    // 같은 속성 재료는 경험치 1.5배
    final same = pet.element != null && Materials.elementOf(m) == pet.element;
    await _givePetExp(
        uid, same ? (base * PetRules.sameElementFood).round() : base,
        bond: PetRules.bondPerFood);
    return true;
  });

  /// 가마솥으로 만든 펫 간식 가방 키 (품질 낮은 것부터). 정령과 헤어지기 전에는 없음
  List<String> get craftedSnackKeys {
    if (!farewellDone) return const [];
    final keys = [
      for (final e in _alc.potions.entries)
        if (e.value > 0 && AlchemyRules.isSpiritKey(e.key)) e.key,
    ]..sort((a, b) => AlchemyRules.parseKey(a)!.quality.index
        .compareTo(AlchemyRules.parseKey(b)!.quality.index));
    return keys;
  }

  /// #565 먹이 주기 창 「펫 간식」 개수 = 상점 간식 + 가마솥 간식
  int get petSnackCount =>
      bagCount(ShopItem.bulssiPotion) +
      craftedSnackKeys.fold<int>(0, (n, k) => n + _alc.count(k));

  /// 펫 간식을 준다 (동행 펫이 아니어도). 가마솥 간식(품질 낮은 것)부터
  Future<bool> feedSnack(String uid) {
    final keys = craftedSnackKeys;
    if (keys.isNotEmpty) return feedCraftedSnack(uid, keys.first);
    return _serial(() async {
      final pet = _pets.byUid(uid);
      if (pet == null || bagCount(ShopItem.bulssiPotion) <= 0) return false;
      final today = await _todayRecord();
      await _save(today.copyWith(
          itemsUsed: [...today.itemsUsed, ShopItem.bulssiPotion.name]));
      await _givePetExp(uid, PetRules.expSnack, bond: PetRules.bondPerSnack);
      await _npcTally(NpcTally.snack);
      return true;
    });
  }

  /// #591 가방의 펫 간식 [id] (고기 간식 · 뿔 껌) 키 — 품질 낮은 것부터
  List<String> treatKeys(PotionId id) => [
        for (final e in _alc.potions.entries)
          if (e.value > 0 && AlchemyRules.parseKey(e.key)?.id == id) e.key,
      ]..sort((a, b) => AlchemyRules.parseKey(a)!.quality.index.compareTo(AlchemyRules.parseKey(b)!.quality.index));

  int treatCount(PotionId id) => treatKeys(id).fold<int>(0, (n, k) => n + _alc.count(k));

  /// 지금 지쳐 있는 펫인지 (뿔 껌을 줄 수 있는지)
  bool petTired(String uid) => _pets.isTired(uid, _clock());

  /// 가마솥 펫 간식 [key] 하나를 펫에게 준다 (품질이 좋을수록 경험치 더).
  /// #591 고기 간식: 경험치 30 · 38 · 45, 친밀도 +3 · 뿔 껌: 지친 펫만, 바로 회복 · 친밀도 +1
  Future<bool> feedCraftedSnack(String uid, String key) =>
      _serial(() async {
    if (!farewellDone || !AlchemyRules.isPetFoodKey(key)) return false;
    final pet = _pets.byUid(uid);
    if (pet == null || _alc.count(key) <= 0) return false;
    final k = AlchemyRules.parseKey(key)!;
    if (k.id == PotionId.hornGum) {
      if (!_pets.isTired(uid, _clock())) return false;
      await _saveAlc(_alc.add(key, -1));
      await _savePets(_pets.copyWith(tired: {
        for (final e in _pets.tired.entries)
          if (e.key != uid) e.key: e.value,
      }));
      await _givePetExp(uid, 0, bond: AlchemyRules.hornGumBond);
      await _npcTally(NpcTally.snack);
      return true;
    }
    await _saveAlc(_alc.add(key, -1));
    if (k.id == PotionId.meatSnack) {
      await _givePetExp(uid, AlchemyRules.meatSnackExp(k.quality), bond: AlchemyRules.meatSnackBond);
    } else {
      await _givePetExp(uid, AlchemyRules.petSnackExp(k.quality), bond: PetRules.bondPerSnack);
    }
    await _npcTally(NpcTally.snack);
    return true;
  });

  /// 자연으로 돌려보낸다: 마석 (5 + 레벨 × 2) + 좋아하던 재료 3개.
  /// 마지막 한 마리와 원정 중인 펫은 돌려보낼 수 없다.
  /// 보낼 수 없는 까닭 (보낼 수 있으면 null). 첫 펫도 보낼 수 있다
  String? releaseBlock(String uid) {
    if (_pets.pets.length <= 1) return '마지막 한 마리는 보낼 수 없어요';
    if (isAway(uid) || petInTraining(uid)) return '원정(훈련) 중이라 지금은 보낼 수 없어요';
    return null;
  }

  /// 정령이 남긴 첫 펫인지 (보내면 말하는 펫이 데리고 다니는 펫으로 바뀜)
  bool isFirstPet(String uid) => uid == _pets.firstPet;

  Future<bool> releasePet(String uid) =>
      _serial(() async {
    final pet = _pets.byUid(uid);
    if (pet == null || releaseBlock(uid) != null) return false;
    // 첫 펫도 보낼 수 있음 — 저장된 첫 펫 uid는 그대로 (이별 장면이 다시 나오지 않게)
    await _grant(0, PetRules.releaseMana(pet.level),
        {pet.info.favorite: PetRules.releaseMaterials});
    final rest = [for (final p in _pets.pets) if (p.uid != uid) p];
    await _savePets(PetState.fromJson({
      ..._pets.toJson(),
      'pets': [for (final p in rest) p.toJson()],
      'companion': _pets.companion == uid ? rest.first.uid : _pets.companion,
    }));
    return true;
  });

  // ───────────── 정령 편지

  /// 각성한 날부터 며칠째인지 (첫날 = 1)
  int get awakenedDays {
    if (_history.isEmpty) return 0;
    final first = _history.first.date;
    final now = _clock();
    return DateTime(now.year, now.month, now.day)
            .difference(DateTime(first.year, first.month, first.day))
            .inDays +
        1;
  }

  bool _letterDue(LetterInfo l) =>
      (l.level != null && player.level.level >= l.level!) ||
      (l.days != null && awakenedDays >= l.days!);

  /// 새로 온 편지 (한 번 알려 주고 null)
  LetterInfo? takeNewLetter() {
    final l = _newLetter;
    _newLetter = null;
    return l;
  }

  LetterInfo? get pendingLetter => _newLetter;

  /// 받은 편지 (받은 순서)
  List<LetterInfo> get receivedLetters => [
        for (final id in _pets.letters)
          for (final l in PetRules.letters)
            if (l.id == id) l,
      ];

  Future<void> _checkLetters() async {
    if (!_pets.farewellDone) return;
    for (final l in PetRules.letters) {
      if (_pets.letters.contains(l.id) || _pets.skippedLetters.contains(l.id)) {
        continue;
      }
      if (!_letterDue(l)) continue;
      // 편지와 선물은 우편함으로 (편지 탭에 계속 남는다)
      await _sendMail(MailItem(
        id: 'spirit_${l.id}',
        kind: MailKind.letter,
        from: firstSpiritName,
        title: l.title,
        body: l.body,
        gifts: {
          if (l.gold > 0) Wallet.gold: l.gold,
          if (l.manaStones > 0) Wallet.manaStone: l.manaStones,
          if (l.snacks > 0) 'item:${ShopItem.bulssiPotion.name}': l.snacks,
          if (l.compasses > 0) 'item:${ShopItem.expeditionCompass.name}': l.compasses,
          if (l.recipeNotes > 0) 'note': l.recipeNotes,
          if (l.eggs > 0) 'egg': l.eggs,
        },
        sentAt: _clock(),
      ));
      await _savePets(_pets.copyWith(letters: [..._pets.letters, l.id]));
      _newLetter = l;
    }
  }
}
