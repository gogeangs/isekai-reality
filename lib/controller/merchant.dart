part of '../app_controller.dart';

/// 묶음 115 떠돌이 상인 (부록 — 떠돌이 상인): 걸어가서 사거나 펫을 보내 사기 · 특별한 물건 · 상인의 부탁
extension MerchantOps on AppController {
  /// 지금 내 단계에서 열린 채집 자리 (납품 의뢰와 같은 기준)
  Set<HarvestKind> get _openHarvestKinds {
    final lv = player.level.level;
    return {
      if (lv >= 5)
        for (final k in HarvestKind.values)
          if (_legacyGates || _harvestAll || lv >= HarvestRules.openLevel(k)) k,
    };
  }

  /// 특별한 물건 후보 (조건이 맞는 것만 · 3장 표)
  Set<MerchantSpecial> get _specialsAllowed {
    final unknownNote = recipeNotes < _unknownRecipeCount;
    return {
      if (featureOpen(Feature.smithy)) MerchantSpecial.gem,
      if (unknownNote) MerchantSpecial.note,
      MerchantSpecial.whetstone,
      if (farewellDone) MerchantSpecial.egg,
      if (farewellDone) MerchantSpecial.rareEgg,
      if (act3Open) MerchantSpecial.ticket,
      if (_shardBooksOpen.isNotEmpty) MerchantSpecial.shard,
      if (farewellDone && _pets.pets.any((p) => p.level >= PetRules.maxLevel)) MerchantSpecial.evoStone,
    };
  }

  /// 아직 모르는 물약 레시피 수 (쪽지로 알 수 있는 것)
  int get _unknownRecipeCount => [
        for (final p in AlchemyRules.all)
          if (!p.public &&
              !AlchemyRules.isPetTreat(p.id) &&
              !AlchemyRules.rewardOnly(p.id) &&
              !_alc.discovered.contains(p.id.name) &&
              !_alc.noted.contains(p.id.name) &&
              (jobsOpen || !AlchemyRules.needsJobs(p.id)) &&
              canBrewKind(p.id))
            p.id,
      ].length;

  /// 아직 다 못 모은 희귀 스킬북의 조각 (오늘 그 책 조각을 얻었으면 빼요 · 하루 한 장 #500)
  List<MaterialId> get _shardBooksOpen => [
        for (final (skill, shard, _) in JobRules.rareBooks)
          if ((!hasBook(skill) || skillLevel(skill) < JobRules.maxSkillLevel) && _shardOpen(shard)) shard,
      ];

  /// 상인이 처음 설 때: 레벨에 맞는 귀한 재료 셋 + 30% 로 특별한 물건 하나
  Map<String, int> _merchantOffers() {
    final out = <String, int>{
      for (final e in MerchantRules.offers(_random, level: player.level.level, openKinds: _openHarvestKinds).entries)
        e.key.name: e.value,
    };
    if (_random.nextDouble() < MerchantRules.specialChance) {
      final sp = MerchantRules.pickSpecial(_random, _specialsAllowed);
      MaterialId? mat;
      if (sp == MerchantSpecial.gem) mat = Materials.elementGem(Element.values[_random.nextInt(Element.values.length)]);
      if (sp == MerchantSpecial.shard) {
        final open = _shardBooksOpen;
        if (open.isNotEmpty) mat = open[_random.nextInt(open.length)];
      }
      if (sp != null && (sp != MerchantSpecial.shard || mat != null)) {
        out[MerchantRules.specialKey(sp, mat)] = sp.price;
      }
    }
    return out;
  }

  // ───────────── 보이는 것

  /// 상인과의 거리 (위치를 모르면 null)
  double? get merchantDistanceM {
    final at = merchantPoint, me = _lastFix?.point;
    if (at == null || me == null) return null;
    return me.distanceTo(at);
  }

  /// 가까이 (80m 안) 있어 바로 살 수 있는지
  bool get merchantNear => (merchantDistanceM ?? double.infinity) <= MerchantRules.reachM;

  /// 이번 상인 심부름 자리 id
  String get _merchantSpotId => '${FetchTrip.merchantPrefix}${_gather.meets}';

  /// 지금 상인에게 사러 간 펫 (한 번에 한 마리)
  FetchTrip? get merchantFetch => _fetch.where((t) => t.spotId == _merchantSpotId).firstOrNull;

  /// 이 물건을 펫이 사러 가는 중인지
  bool merchantReserved(String key) => merchantFetch?.buys.containsKey(key) ?? false;

  /// 이 물건을 이미 샀는지 (가까이서 산 것 · 펫이 사러 간 것 모두 「팔렸어요」/「사러 가는 중」)
  bool merchantSoldKey(String key) => _gather.sold.contains(key);

  /// 물건 이름 · 그림 · 한 줄
  ({String name, String line, String? image, MaterialId? mat}) merchantItem(String key) {
    final sp = MerchantRules.specialOf(key);
    final m = MerchantRules.specialMat(key);
    return switch (sp) {
      null => (name: Materials.info(m!).name, line: Materials.info(m).description, image: null, mat: m),
      MerchantSpecial.gem => (name: Materials.info(m!).name, line: Materials.info(m).description, image: null, mat: m),
      MerchantSpecial.shard =>
        (name: Materials.info(m!).name, line: '열 장을 모으면 희귀 스킬북 한 권이 돼요.', image: null, mat: m),
      MerchantSpecial.note => (
          name: '레시피 쪽지',
          line: '공방에서 읽으면 아직 모르는 물약의 재료를 알 수 있어요.',
          image: 'assets/images/item_recipe_note.webp',
          mat: null
        ),
      MerchantSpecial.whetstone =>
        (name: '도르군의 숫돌', line: '강화 한 번을 꼭 성공시켜요.', image: 'assets/images/item_whetstone.webp', mat: null),
      MerchantSpecial.egg =>
        (name: EggGrade.common.label, line: '품으면 펫이 태어나요.', image: 'assets/images/${EggGrade.common.image}.webp', mat: null),
      MerchantSpecial.rareEgg =>
        (name: EggGrade.rare.label, line: '희귀한 펫이 태어나요.', image: 'assets/images/${EggGrade.rare.image}.webp', mat: null),
      MerchantSpecial.ticket =>
        (name: '모집권', line: '주점에서 모험가를 한 명 모집해요.', image: 'assets/images/item_recruitTicket.webp', mat: null),
      MerchantSpecial.evoStone => (
          name: Materials.info(MaterialId.evoStone).name,
          line: Materials.info(MaterialId.evoStone).description,
          image: null,
          mat: MaterialId.evoStone
        ),
    };
  }

  // ───────────── 사기

  /// 받는다 (가방이 가득하면 다른 재료와 같은 규칙 · 우편)
  Future<void> _grantMerchantItem(String key) async {
    final sp = MerchantRules.specialOf(key);
    final m = MerchantRules.specialMat(key);
    switch (sp) {
      case null || MerchantSpecial.gem || MerchantSpecial.shard:
        if (m != null) await _grant(0, 0, {m: 1});
      case MerchantSpecial.evoStone:
        await _grant(0, 0, {MaterialId.evoStone: 1});
      case MerchantSpecial.note:
        await _savePets(_pets.copyWith(recipeNotes: _pets.recipeNotes + 1));
      case MerchantSpecial.whetstone:
        await _saveNpc(_npc.copyWith(whetstones: _npc.whetstones + 1));
      case MerchantSpecial.ticket:
        _act3 = _act3.copyWith(tickets: _act3.tickets + 1);
        await _saveAct3();
      case MerchantSpecial.egg || MerchantSpecial.rareEgg:
        final g = sp == MerchantSpecial.egg ? EggGrade.common : EggGrade.rare;
        if (bagFree <= 0) {
          await _bagOverflowTo({g.key: 1});
        } else {
          final p = _pets;
          await _savePets(p.copyWith(
            eggs: [...p.eggs, PetEgg(id: 'egg${p.nextId}', source: 'merchant', element: mainElement?.name, grade: g)],
            nextId: p.nextId + 1,
          ));
        }
    }
  }

  /// 가까이 (80m 안) 있을 때 값 단추로 바로 산다
  Future<bool> buyFromMerchant(String key) => _serial(() async {
        if (!merchantHere || !merchantNear) return false;
        final price = _gather.offers[key];
        if (price == null || player.gold < price || merchantSoldKey(key) || merchantReserved(key)) return false;
        // 책 조각은 그 책의 하루 한 장 한도 안에서만
        if (MerchantRules.specialOf(key) == MerchantSpecial.shard &&
            !_shardOpen(MerchantRules.specialMat(key)!)) {
          return false;
        }
        final today = await _todayRecord();
        await _save(today.copyWith(spends: DailyRecord.addCounts(today.spends, {Wallet.gold: price})));
        await _grantMerchantItem(key);
        await _saveGather(_gather.copyWith(sold: [..._gather.sold, key]));
        return true;
      });

  /// 펫 보내서 사기: 그 펫이 상인에게 닿는 때가 상인이 떠나기 전이어야 해요 (늦으면 「늦어요」)
  FetchPlan planMerchantFetch(String petUid) {
    final at = merchantPoint;
    if (!merchantHere || at == null) return const FetchPlan(ExpeditionCheck.busy);
    final from = _lastFix?.point;
    if (from == null) return const FetchPlan(ExpeditionCheck.needsLocation);
    final pet = petUid.isEmpty ? null : _pets.byUid(petUid);
    if (petUid.isNotEmpty && pet == null) return const FetchPlan(ExpeditionCheck.busy);
    if (petUid.isEmpty && farewellDone) return const FetchPlan(ExpeditionCheck.busy);
    final flying = pet == null || PetRules.info(pet.species).flies;
    final route = flying ? null : routeTo(_merchantSpotId);
    final dist = route?.lengthM ?? from.distanceTo(at);
    final (cost0, oneWay) = _expeditionCostTime(dist, pet);
    final cost = math.max(1, (cost0 / 2).ceil());
    final time = oneWay * 2;
    final ExpeditionCheck check;
    if (merchantFetch != null || isAway(pet?.uid) || (pet == null && activeExpeditions.any((e) => e.petUid == null))) {
      check = ExpeditionCheck.busy;
    } else if (pet != null && _pets.isTired(pet.uid, _clock())) {
      check = ExpeditionCheck.tired;
    } else if (pet != null && petInTraining(pet.uid)) {
      check = ExpeditionCheck.training;
    } else if (mpShown < cost) {
      check = ExpeditionCheck.notEnoughMp;
    } else if (!_clock().add(oneWay).isBefore(_gather.merchantUntil!)) {
      check = ExpeditionCheck.late;
    } else {
      check = ExpeditionCheck.ok;
    }
    return FetchPlan(check, mpCost: cost, time: time, routeReady: flying || route != null);
  }

  /// 걷는 펫의 상인 길을 미리 찾는다 (펫 고르기 창이 열릴 때)
  Future<void> prepareMerchantRoute() async {
    final at = merchantPoint;
    if (at == null) return;
    try {
      await prepareRouteTo(_merchantSpotId, at);
    } catch (e) {
      debugPrint('상인 길 찾기 실패: $e');
    }
  }

  /// 보낼 수 있는 상대 (이별 전에는 정령 '' · 뒤에는 펫)
  List<String> get merchantSenders => farewellDone ? [for (final p in _pets.pets) p.uid] : const [''];

  String senderName(String uid) => uid.isEmpty ? firstSpiritName : (_pets.byUid(uid)?.name ?? '펫');

  /// 펫을 보내 산다: 금화를 먼저 낸다 (고른 물건 값의 합). 보낸 뒤에는 취소할 수 없다
  Future<ExpeditionCheck> sendMerchantFetch(String petUid, List<String> keys) async {
    final walker = petUid.isEmpty ? null : _pets.byUid(petUid);
    if (walker != null && !PetRules.info(walker.species).flies) await prepareMerchantRoute();
    return _serial(() async {
      await refreshVitals();
      await _settleMpBeforeSpend();
      final buys = <String, int>{};
      for (final k in keys) {
        final price = _gather.offers[k];
        if (price == null || merchantSoldKey(k) || merchantReserved(k)) return ExpeditionCheck.busy;
        buys[k] = price;
      }
      if (buys.isEmpty) return ExpeditionCheck.busy;
      final total = buys.values.fold<int>(0, (t, v) => t + v);
      if (player.gold < total) return ExpeditionCheck.busy;
      final plan = planMerchantFetch(petUid);
      if (!plan.ok) return plan.check;
      if (!await _spendMp(plan.mpCost)) return ExpeditionCheck.notEnoughMp;
      final today = await _todayRecord();
      await _save(today.copyWith(spends: DailyRecord.addCounts(today.spends, {Wallet.gold: total})));
      final now = _clock();
      final at = merchantPoint!;
      final flying = walker == null || PetRules.info(walker.species).flies;
      final route = flying ? null : routeTo(_merchantSpotId);
      final from = _lastFix?.point;
      final t = FetchTrip(
        spotId: _merchantSpotId,
        petUid: petUid,
        petName: senderName(petUid),
        lat: at.lat,
        lng: at.lng,
        startedAt: now,
        returnAt: now.add(plan.time),
        mpCost: plan.mpCost,
        fromLat: from?.lat,
        fromLng: from?.lng,
        route: route != null && route.followsRoads ? [for (final p in route.points) (p.lat, p.lng)] : const [],
        sky: flying,
        distanceM: route?.lengthM ?? (from?.distanceTo(at) ?? 0),
        buys: buys,
      );
      _fetch = [..._fetch, t];
      await _saveVitals();
      await _saveFetch();
      // 그 순간 내 것으로 잡힘 (다시 살 수 없음)
      await _saveGather(_gather.copyWith(sold: [..._gather.sold, ...buys.keys]));
      unawaited(notifier?.schedule(NotifyId.fetch, t.returnAt, '${josa(t.petName, '이/가')} 돌아왔어요',
          '떠돌이 상인에게서 산 것을 가져왔어요'));
      _notify();
      return ExpeditionCheck.ok;
    });
  }

  /// 돌아온 펫이 상인에게서 산 것을 넣는다 ([_settleFetches] 에서)
  Future<String> _settleMerchantFetch(FetchTrip t) async {
    for (final k in t.buys.keys) {
      await _grantMerchantItem(k);
    }
    return '${josa(t.petName, '이/가')} 사 왔어요! ${[for (final k in t.buys.keys) merchantItem(k).name].join(', ')}';
  }

  // ───────────── 상인의 부탁 (5-1장)

  /// 상인 창을 처음 열 때 (부탁이 없으면) 새 부탁이 생겨요. 건넨 만남에는 새로 생기지 않아요
  Future<void> ensureMerchantRequest() => _serial(() async {
        final g = _gather;
        if (!merchantHere || g.requestMat != null || g.requestDoneMeet == g.meets) return;
        final lv = player.level.level;
        final selling = {for (final k in g.offers.keys) if (Materials.byName(k) case final m?) m};
        final pool = DeliverRules.pool(level: lv, openKinds: _openHarvestKinds, oreAct: oreAct);
        final m = MerchantRules.pickRequest(_random.nextInt(1 << 30), pool, selling);
        if (m == null) return;
        await _saveGather(g.copyWith(requestMat: m.name, requestTarget: DeliverRules.target(m, lv), requestLevel: lv));
      });

  MaterialId? get merchantRequest => _gather.requestMat == null ? null : Materials.byName(_gather.requestMat!);

  /// 이번 만남에 부탁을 이미 건넸는지 (「고마워! 다음에 또 부탁할게.」)
  bool get merchantRequestDone => merchantHere && _gather.requestMat == null && _gather.requestDoneMeet == _gather.meets;

  /// 건넬 수 있는지: 가까이 (80m 안) · 수가 넉넉
  bool get canGiveMerchantRequest {
    final m = merchantRequest;
    return m != null && merchantHere && merchantNear && player.materialExact(m) >= _gather.requestTarget;
  }

  /// 부탁 재료를 건넨다 → 납품 의뢰와 같은 보상 (의뢰 게시판의 의뢰 수에는 들어가지 않음)
  Future<bool> giveMerchantRequest() => _serial(() async {
        final m = merchantRequest;
        if (m == null || !canGiveMerchantRequest) return false;
        final n = _gather.requestTarget;
        final lv = _gather.requestLevel;
        final today = await _todayRecord();
        await _save(today.copyWith(
            spends: DailyRecord.addCounts(today.spends, {m.name: n}),
            counters: DailyRecord.addCounts(today.counters, {'merchantRequest': 1})));
        final reward = <MaterialId, int>{};
        LootRules.questTier(lv, _random).forEach((k, v) => reward[k] = (reward[k] ?? 0) + v);
        await _grant(await _knackGold(errandGold(DeliverRules.baseGold)) + DeliverRules.bonusGold(m, n), 0, reward,
            title: '상인의 부탁: ${Materials.info(m).name} $n개');
        await _saveGather(_gather.copyWith(clearRequest: true, requestDoneMeet: _gather.meets));
        return true;
      });
}
