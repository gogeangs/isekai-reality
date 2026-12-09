part of '../app_controller.dart';

/// #576 지도에 떨어진 물건을 펫이 가져오기 (지역 재료 · 숨은 보물 상자). 싸움 없음
class FetchPlan {
  const FetchPlan(this.check, {this.mpCost = 0, this.time = Duration.zero});
  final ExpeditionCheck check;
  final int mpCost;

  /// 다녀오는 시간 (가고 오기)
  final Duration time;
  bool get ok => check == ExpeditionCheck.ok;
}

extension FetchOps on AppController {
  static const _fetchKey = 'fetch';

  Future<void> _saveFetch() => _saveJson(_fetchKey, {'list': [for (final t in _fetch) t.toJson()]});

  /// 가져오러 간 펫들
  List<FetchTrip> get fetchTrips => _fetch;

  /// 이 자리를 가지러 간 펫 (없으면 null)
  FetchTrip? fetchFor(HarvestSpot s) => _fetch.where((t) => t.spotId == s.id).firstOrNull;

  bool _onFetch(String? petUid) => petUid != null && _fetch.any((t) => t.petUid == petUid);

  /// 펫을 보낼 수 있는지 · 기력(원정의 절반쯤) · 다녀오는 시간 (원정 속도 · 펫 특기 그대로)
  FetchPlan planFetch(HarvestSpot s, String petUid) {
    if (!farewellDone || !isTreasure(s)) return const FetchPlan(ExpeditionCheck.busy);
    final from = _lastFix?.point;
    if (from == null) return const FetchPlan(ExpeditionCheck.needsLocation);
    final pet = _pets.byUid(petUid);
    if (pet == null) return const FetchPlan(ExpeditionCheck.busy);
    final dist = from.distanceTo(s.point);
    final (cost0, oneWay) = _expeditionCostTime(dist, pet);
    final cost = math.max(1, (cost0 / 2).ceil());
    final time = oneWay * 2;
    final ExpeditionCheck check;
    if (fetchFor(s) != null || isAway(pet.uid)) {
      check = ExpeditionCheck.busy;
    } else if (_pets.isTired(pet.uid, _clock())) {
      check = ExpeditionCheck.tired;
    } else if (petInTraining(pet.uid)) {
      check = ExpeditionCheck.training;
    } else if (mpShown < cost) {
      check = ExpeditionCheck.notEnoughMp;
    } else {
      check = ExpeditionCheck.ok;
    }
    return FetchPlan(check, mpCost: cost, time: time);
  }

  /// 펫을 보낸다 (기력은 보내는 순간 — 원정과 같은 한 길 [_spendMp])
  Future<ExpeditionCheck> sendFetch(HarvestSpot s, String petUid) => _serial(() async {
        await refreshVitals();
        await _settleMpBeforeSpend();
        final plan = planFetch(s, petUid);
        if (!plan.ok) return plan.check;
        final pet = _pets.byUid(petUid);
        if (pet == null) return ExpeditionCheck.busy;
        if (!await _spendMp(plan.mpCost)) return ExpeditionCheck.notEnoughMp;
        final now = _clock();
        final t = FetchTrip(
          spotId: s.id,
          petUid: pet.uid,
          petName: pet.name,
          lat: s.point.lat,
          lng: s.point.lng,
          startedAt: now,
          returnAt: now.add(plan.time),
          mpCost: plan.mpCost,
        );
        _fetch = [..._fetch, t];
        await _saveVitals();
        await _saveFetch();
        unawaited(notifier?.schedule(NotifyId.fetch, t.returnAt, '${josa(pet.name, '이/가')} 돌아왔어요',
            '지도에서 주운 것을 가져왔어요'));
        _notify();
        return ExpeditionCheck.ok;
      });

  /// 바로 돌아오기 (원정과 같은 마석 값)
  int fetchRushCost(FetchTrip t) => VitalRules.rushCost(math.max(0, t.returnAt.difference(_clock()).inSeconds));
  bool canRushFetchByAd(FetchTrip t) => adsReady && !t.back(_clock()) && !t.adUsed;

  Future<bool> rushFetch(FetchTrip t, {bool byAd = false}) async {
    if (byAd && (!canRushFetchByAd(t) || !await _watchAd('expedition_rush'))) return false;
    return _serial(() async {
      final cur = _fetch.where((x) => x.spotId == t.spotId && x.petUid == t.petUid).firstOrNull;
      if (cur == null || cur.back(_clock())) return false;
      if (!byAd) {
        final cost = fetchRushCost(cur);
        if (player.manaStones < cost) return false;
        final today = await _todayRecord();
        await _save(today.copyWith(spends: DailyRecord.addCounts(today.spends, {Wallet.manaStone: cost})));
      }
      _fetch = [
        for (final x in _fetch)
          identical(x, cur) ? x.copyWith(returnAt: _clock(), adUsed: byAd ? true : null) : x,
      ];
      await _saveFetch();
      unawaited(notifier?.cancel(NotifyId.fetch));
      await refreshVitals();
      _notify();
      return true;
    });
  }

  /// 돌아온 펫이 가져온 것을 받는다 (줍기 · 상자 열기와 같은 보상). 알림 줄은 [takeFetchNotices]
  Future<void> _settleFetches() async {
    final now = _clock();
    final done = [for (final t in _fetch) if (t.back(now)) t];
    if (done.isEmpty) return;
    _fetch = [for (final t in _fetch) if (!t.back(now)) t];
    await _saveFetch();
    for (final t in done) {
      final spot = HarvestSpot(id: t.spotId, kind: HarvestKind.relic, point: GeoPoint(t.lat, t.lng));
      Map<MaterialId, int>? mats;
      try {
        if (_isSkyChest(spot)) {
          mats = await _openSky(spot);
        } else if (_isRegionMat(spot)) {
          mats = await _openRegionMat(spot);
        }
      } catch (_) {
        mats = null;
      }
      final who = josa(t.petName, '이/가');
      _fetchNotices.add(mats == null
          ? '$who 돌아왔지만 이미 누가 가져간 뒤였어요'
          : '$who 가져왔어요! ${[
              '금화 +$_lastTreasureGold',
              for (final e in mats.entries) '${Materials.info(e.key).name} +${e.value}',
            ].join(', ')}');
    }
  }

  /// 펫이 가져온 것 알림 (한 번씩)
  List<String> takeFetchNotices() {
    final out = [..._fetchNotices];
    _fetchNotices.clear();
    return out;
  }
}
