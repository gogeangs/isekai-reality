part of 'map_screen.dart';

// 네이버 지도 한 겹 (map_screen 에서 나눔): 표시(몬스터·채집·장소·원정)
// 튜토리얼·안내 카메라, 원정 펫 움직임과 말풍선, 화면 밖 표시

class _NaverMapLayer extends StatefulWidget {
  const _NaverMapLayer({
    required this.controller,
    this.safeTop = 0,
    this.safeBottom = 0,
    this.onUserMove,
    this.onRush,
  });

  final AppController controller;

  /// 사용자가 지도를 움직이거나 눌렀을 때 (원정 띠 접기)
  final VoidCallback? onUserMove;

  /// 원정 중인 정령·펫을 눌렀을 때 (바로 돌아오기)
  final void Function(Expedition ex)? onRush;

  /// 위 패널·아래 카드가 덮는 높이. 그 뒤에 숨은 몬스터는 가장자리 표시로 알린다.
  final double safeTop;
  final double safeBottom;

  @override
  State<_NaverMapLayer> createState() => _NaverMapLayerState();
}

class _NaverMapLayerState extends State<_NaverMapLayer> {
  NaverMapController? _map;
  int _drawnSpawns = -1;
  String? _drawnFix;
  String? _drawnSpirit;
  String? _drawnMerchant;
  String? _drawnHarvest;

  static NLatLng _ll(GeoPoint p) => NLatLng(p.lat, p.lng);

  @override
  void didUpdateWidget(covariant _NaverMapLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    _redraw();
    _focusRequested();
  }

  /// 위쪽 띠에서 「상인 보기」를 눌렀을 때 그 자리로
  Future<void> _focusRequested() async {
    final map = _map;
    if (map == null) return;
    final p = widget.controller.takeMapFocus();
    if (p == null) return;
    try {
      await map.updateCamera(
          NCameraUpdate.scrollAndZoomTo(target: _ll(p), zoom: 16));
    } catch (_) {}
  }

  /// 장소·몬스터·내 위치를 다시 그린다 (바뀐 게 있을 때만)
  /// 앱에 들어 있는 그림 목록 (지도는 없는 그림을 못 그려서 먼저 확인한다)
  static Set<String>? _assets;

  /// 빛을 이미 보여 준 이긴 원정
  final Set<String> _burstShown = {};

  /// 정령이 도착해 이기면 몬스터 자리에서 빛이 잠깐(1초쯤) 흩어진다
  Future<void> _burstWins(
      NaverMapController map, List<Expedition> actives, DateTime now) async {
    for (final ex in actives) {
      final key = '${ex.spawnId}|${ex.petUid}';
      if (ex.cleared != true || _burstShown.contains(key)) continue;
      _burstShown.add(key);
      // 앱을 연 지 한참 지난 도착은 건너뛴다 (방금 일어난 일만)
      if (now.difference(ex.arriveAt) > const Duration(seconds: 20)) continue;
      final id = 'burst_${ex.spawnId}';
      try {
        await map.addOverlay(NMarker(
          id: id,
          position: NLatLng(ex.lat, ex.lng),
          icon: const NOverlayImage.fromAssetImage(
              'assets/images/fx_hit_light.webp'),
          size: const Size(84, 84),
          anchor: const NPoint(0.5, 0.5),
        ));
      } catch (_) {
        continue;
      }
      Timer(const Duration(milliseconds: 1100), () {
        try {
          map.deleteOverlay(
              NOverlayInfo(type: NOverlayType.marker, id: id));
        } catch (_) {}
      });
    }
  }

  /// 원정 간 펫 지도 그림 (D): 지도용 pet_map_<종류>.png → 펫 그림 → 원정 아이콘
  String _petMapAsset(AppController c, Expedition ex) {
    Pet? pet;
    for (final p in c.pets.pets) {
      if (p.uid == ex.petUid) pet = p;
    }
    if (pet == null) return 'assets/images/icon_expedition.webp';
    final have = _assets ?? const <String>{};
    final map = 'assets/images/pet_map_${pet.species.name}.webp';
    if (have.contains(map)) return map;
    final art = PetRules.info(pet.species).asset(adult: pet.adult);
    return have.contains(art) ? art : 'assets/images/icon_expedition.webp';
  }

  Future<void> _redraw() async {
    if (_assets == null) {
      try {
        _assets = (await AssetManifest.loadFromAssetBundle(rootBundle))
            .listAssets()
            .toSet();
      } catch (_) {
        _assets = const {};
      }
    }
    final map = _map;
    if (map == null) return;
    final c = widget.controller;
    final fix = c.lastFix;
    final fixKey = fix == null
        ? null
        : '${fix.point.lat.toStringAsFixed(5)},${fix.point.lng.toStringAsFixed(5)}';
    final spawns = c.todaySpawns;
    // #598 펫 심부름도 원정과 같은 모양으로 (길 · 펫 · 물건 고리)
    final actives = [...c.activeExpeditions, ...c.fetchPaths];
    final positions = [for (final e in actives) e.positionAt(c.now)];
    // 이긴 원정은 도착하면 목표 표시를 지운다 → 결과가 바뀌면 다시 그림
    final spiritKey = positions.isEmpty
        ? null
        : [
            for (var i = 0; i < positions.length; i++)
              '${positions[i].$1.toStringAsFixed(4)},'
                  '${positions[i].$2.toStringAsFixed(4)}'
                  '${actives[i].cleared == true ? 'W' : ''}'
                  '${_isFetch(actives[i]) && actives[i].goingAt(c.now) ? 'G' : ''}',
          ].join('|');
    final merchantAt = c.merchantPoint;
    final merchantKey =
        merchantAt == null ? null : '${c.merchantMinutesLeft}';
    // 채집 자리(안내 꽃·길 찾기)·안내 대상·먼 눈·바람 따라 걷기가 바뀌어도 다시 그림
    final harvestKey = [
      for (final h in c.harvestSpots)
        '${h.id}@${h.point.lat.toStringAsFixed(5)},${h.point.lng.toStringAsFixed(5)}',
      'g:${c.guideMapTarget?.id}',
      'f:${c.skillTimedOn(JobSkill.manaSense)}',
      // 잿빛 틈 (자리·닫힘)
      'r:${c.riftPoint?.lat},${c.riftPoint?.lng},${c.riftClosedToday}',
      // 하늘에 뜬 섬 (섬·자리·오름·닫힘)
      's:${c.skyIsland?.isle.index},${c.skyIsland?.point.lat},${c.skyIsland?.climbed},${c.skyIsland?.cleared}',
    ].join('|');
    if (_drawnSpawns == spawns.length &&
        _drawnFix == fixKey &&
        _drawnSpirit == spiritKey &&
        _drawnMerchant == merchantKey &&
        _drawnHarvest == harvestKey) {
      return;
    }
    _drawnHarvest = harvestKey;
    _drawnSpawns = spawns.length;
    _drawnFix = fixKey;
    _drawnSpirit = spiritKey;
    _drawnMerchant = merchantKey;

    final area = c.area;
    final visited = c.everVisitedPlaceIds;

    _sized.clear();
    _routes.clear();
    _petMarkers.clear();
    _facingLeft.clear();
    _talkOpen = null;
    final overlays = <NAddableOverlay>{
      for (final place in area.places)
        NMarker(
          id: 'place_${place.id}',
          position: _ll(place.point),
          icon: NOverlayImage.fromAssetImage(visited.contains(place.id)
              ? placeIconAsset(place.kind)
              : 'assets/images/map_unknown.webp'),
          size: const Size(46, 46),
          caption: NOverlayCaption(
            text: visited.contains(place.id) ? place.name : '???',
          ),
        ),
      // 시내 전체에 몬스터가 많아 이름은 빼고 그림만. 수식어 몬스터만 수식어를
      // 등급 색으로 보여 준다 . 누르면 직접 사냥·정령 보내기
      for (final spawn in spawns)
        _monster(c, spawn, fix?.point),
      // 채집 자리: 1.5km 안, 남은 횟수는 점으로
      for (final h in c.harvestSpots)
        if (fix == null ||
            h.point.distanceTo(fix.point) <= c.harvestMapRadius)
          _harvest(c, h),
      // 원정 목표: 원정 동안 그대로 보이고 깃발 + 금빛 고리.
      // 직접 사냥은 못 하고, 누르면 「이슬이 가는 중이에요 · 9분」
      // #598 심부름: 물건 자리에 금빛 고리 (펫이 물건에 닿으면 사라짐 · 물건 그림은 채집 자리 그대로)
      for (var i = 0; i < actives.length; i++)
        if (_isFetch(actives[i]) && actives[i].goingAt(c.now) && !actives[i].spawnId.startsWith('fetch:${FetchTrip.merchantPrefix}'))
          NMarker(
            id: 'fetch_ring_$i',
            position: NLatLng(actives[i].lat, actives[i].lng),
            icon: const NOverlayImage.fromAssetImage('assets/images/map_target_ring.webp'),
            size: const Size(72, 72),
            anchor: const NPoint(0.5, 0.5),
            isHideCollidedSymbols: true,
          )..setOnTapListener((_) => _fetchTapped(actives[i])),
      for (var i = 0; i < actives.length; i++)
        // 이긴 원정(도착해서 결과가 정해짐)은 몬스터·고리·글자 없이
        if (actives[i].cleared != true && !_isFetch(actives[i])) ...[
        NMarker(
          id: 'target_ring_$i',
          position: NLatLng(actives[i].lat, actives[i].lng),
          icon: const NOverlayImage.fromAssetImage(
              'assets/images/map_target_ring.webp'),
          size: const Size(72, 72),
          anchor: const NPoint(0.5, 0.5),
          isHideCollidedSymbols: true,
        )..setOnTapListener((_) => _targetTapped(actives[i])),
        NMarker(
          id: 'target_$i',
          position: NLatLng(actives[i].lat, actives[i].lng),
          icon: const NOverlayImage.fromAssetImage(
              'assets/images/map_monster.webp'),
          size: const Size(48, 48),
          anchor: const NPoint(0.5, 0.5),
          alpha: 0.9,
          caption: const NOverlayCaption(
            text: '원정 목표',
            textSize: 11,
            color: AppColors.goldBright,
            haloColor: AppColors.abyss,
          ),
        )..setOnTapListener((_) => _targetTapped(actives[i])),
      ],
      // #598 정령·펫이 따라가는 길: 남은 길에 펫 종류 색 둥근 점선 (원정 · 심부름 같은 모양, 나는 펫도 같음).
      // 지나간 길은 사라지고, 돌아올 때는 내 쪽을 가리킨다. 바탕 선은 없음
      // (지도는 완전히 투명한 선 위에는 무늬를 그리지 않아서 거의 보이지 않는 선을 깜)
      // #606 무늬 그림은 선 두께에 맞춰 줄어든다 → 두께를 점 크기로 (화면 기준 dp 라 지도를 키우거나
      // 줄여도 · 기울여도 점 크기와 점 사이가 같다)
      for (var i = 0; i < actives.length; i++)
        if (_routeCoords(actives[i], c.now) case final coords?)
          _routes[i] = NPathOverlay(
            id: 'route_$i',
            coords: coords,
            width: _dotWidth,
            color: const Color(0x02FFFFFF),
            outlineWidth: 0,
            outlineColor: const Color(0x00000000),
            patternImage: NOverlayImage.fromAssetImage(PetRules.trailDot(_speciesOf(c, actives[i]))),
            patternInterval: _stepGap,
          ),
      for (var i = 0; i < actives.length; i++)
        _petMarkers[i] = NMarker(
          id: 'spirit_$i',
          position: NLatLng(positions[i].$1, positions[i].$2),
          icon: NOverlayImage.fromAssetImage(_walkerAsset(c, actives[i])),
          size: const Size(42, 46),
          // 지도를 기울여도 눕지 않게 (언제나 화면 기준으로 서 있기)
          isFlat: false,
          isIconPerspectiveEnabled: false,
          caption:
              NOverlayCaption(text: actives[i].petName ?? c.firstSpiritName),
        )..setOnTapListener((_) => _isFetch(actives[i]) ? _fetchTapped(actives[i]) : widget.onRush?.call(actives[i])),
      // 잿빛 틈: 걸어서 가면 무료로 들어간다 (원정 불가)
      if (c.riftPoint case final rift?)
        NMarker(
          id: 'rift',
          position: _ll(rift),
          icon: const NOverlayImage.fromAssetImage('assets/images/map_rift.webp'),
          size: const Size(64, 64),
          anchor: const NPoint(0.5, 0.5),
          alpha: c.riftClosedToday ? 0.5 : 1,
          caption: NOverlayCaption(
            text: c.riftClosedToday ? '잿빛 틈 · ${Act2Rules.closedLine}' : '잿빛 틈',
            color: const Color(0xFFD9D3E2),
            haloColor: AppColors.abyss,
          ),
        )
          ..setGlobalZIndex(255000)
          ..setOnTapListener((_) {
            if (mounted) openRift(context, c);
          }),
      // 하늘에 뜬 섬: 걸어서 섬 아래까지 가면 오른다
      if (c.skyIsland case final sky?)
        NMarker(
          id: 'highland',
          position: _ll(sky.point),
          icon: NOverlayImage.fromAssetImage(sky.info.marker),
          size: const Size(66, 66),
          anchor: const NPoint(0.5, 0.5),
          alpha: sky.cleared ? 0.55 : 1,
          caption: NOverlayCaption(
            text: sky.cleared ? '${sky.info.place} · 문이 닫혔어요' : sky.info.place,
            color: const Color(0xFFE3F2FF),
            haloColor: AppColors.abyss,
          ),
        )
          ..setGlobalZIndex(255001)
          ..setOnTapListener((_) {
            if (mounted) openSkyIsland(context, c);
          }),
      // 떠돌이 상인: 누르면 거리와 상관없이 바로 상점
      if (merchantAt != null)
        NMarker(
          id: 'merchant',
          position: _ll(merchantAt),
          icon: const NOverlayImage.fromAssetImage('assets/images/merchant.webp'),
          size: const Size(58, 58),
          caption: NOverlayCaption(
            text: '떠돌이 상인 · ${c.merchantMinutesLeft}분',
            color: AppColors.goldBright,
            haloColor: AppColors.abyss,
          ),
        )..setOnTapListener((_) {
            if (mounted) showMerchantSheet(context, c);
          }),
      if (fix != null)
        NMarker(
          id: 'player',
          position: _ll(fix.point),
          icon: const NOverlayImage.fromAssetImage(
              'assets/images/map_player.webp'),
          // 내 위치는 몬스터보다 조금 크게
          size: const Size(64, 64),
          caption: NOverlayCaption(text: c.profile.name),
        ),
    };

    await map.clearOverlays();
    await map.addOverlayAll(overlays);
    await _burstWins(map, actives, c.now);
    _scale = -1;
    await _resize();
    await _findHidden();
    await _tutorialCamera();
    // 그린 뒤에도 비출 자리를 다시 알린다 (지도가 움직였을 수 있다)
    await _publishTutorialTarget();
    if (_anim == null && actives.isNotEmpty && mounted) {
      await _updateScale();
      _startAnim();
    }
  }

  // ───────────── 튜토리얼: 나와 튜토리얼 몬스터가 화면 위쪽 절반에
  // 함께 보이게 지도를 맞추고, 몬스터 자리를 밝게 비출 곳으로 알린다

  String? _fittedFor;
  bool _movedToFix = false;

  Future<void> _tutorialCamera() async {
    final map = _map;
    final c = widget.controller;
    final fix = c.lastFix;
    if (map == null || fix == null) return;
    // 위치를 처음 받으면 내 자리로 (위치 전 기본 자리를 계속 보여 주지 않게)
    if (!_movedToFix && !c.inTutorial) {
      _movedToFix = true;
      try {
        await map.updateCamera(
            NCameraUpdate.scrollAndZoomTo(target: _ll(fix.point), zoom: 15));
      } catch (_) {}
      return;
    }
    // Lv.3~6 안내(안내 몬스터·꽃)도 같은 방식으로
    final spawn = c.guideMapTarget;
    if (spawn == null) {
      tutorialMonsterRect.value = null;
      return;
    }
    _movedToFix = true;
    final key = '${spawn.id}@${spawn.point.lat.toStringAsFixed(5)}';
    if (key == _fittedFor) return;
    _fittedFor = key;
    final h = _size.height <= 0 ? 800.0 : _size.height;
    final dist = spawn.point.distanceTo(fix.point).clamp(20.0, 2000.0);
    // 나와 몬스터 사이가 화면 높이의 약 1/5(첫째)·1/4(둘째)가 되게
    final frac = dist < 100 ? 0.2 : 0.26;
    final mPerDp = dist / (frac * h);
    final zoom = (math.log(156543.03 * math.cos(fix.point.lat * math.pi / 180) /
                mPerDp) /
            math.ln2)
        .clamp(13.5, 18.0);
    // 내 자리가 화면 가운데보다 조금 위(몬스터는 그 위)에 오도록 남쪽으로 조금 비킨다
    final realMPerDp =
        156543.03 * math.cos(fix.point.lat * math.pi / 180) / math.pow(2, zoom);
    final shiftM = (0.04 * h) * realMPerDp;
    final target =
        GeoPoint(fix.point.lat - shiftM / 111320, fix.point.lng);
    try {
      await map.updateCamera(
          NCameraUpdate.scrollAndZoomTo(target: _ll(target), zoom: zoom));
    } catch (_) {}
    await _publishTutorialTarget();
  }

  Future<void> _publishTutorialTarget() async {
    final map = _map;
    final c = widget.controller;
    final spawn = c.guideMapTarget;
    if (map == null || spawn == null || c.lastFix == null) {
      if (tutorialMonsterRect.value != null) tutorialMonsterRect.value = null;
      return;
    }
    try {
      final pt = await map.latLngToScreenLocation(_ll(spawn.point));
      if (!mounted) return;
      final box = context.findRenderObject();
      if (box is! RenderBox || !box.hasSize) return;
      final at = box.localToGlobal(Offset(pt.x, pt.y));
      // 화면 밖이면 알리지 않는다 (가운데 그림으로 대신)
      final size = MediaQuery.sizeOf(context);
      if (at.dx < 30 || at.dx > size.width - 30 || at.dy < 60 ||
          at.dy > size.height - 120) {
        tutorialMonsterRect.value = null;
        return;
      }
      tutorialMonsterRect.value = Rect.fromCenter(center: at, width: 96, height: 96);
    } catch (_) {}
  }

  // ───────────── 원정: 목표·발자국·펫 움직임·말풍선

  final Map<int, NPathOverlay> _routes = {};
  final Map<int, NMarker> _petMarkers = {};
  Timer? _anim;
  int _frame = 0;
  DateTime? _nextTalk;
  int _talkTurn = 0;
  NInfoWindow? _talkOpen;
  final _rng = math.Random();

  /// 발자국 사이 (화면 dp)
  static const double _stepGap = 26;

  /// #606 점선 한 점의 크기 (선 두께 = 무늬 그림 크기 · 테 포함 지름 약 10dp, 안쪽 색 점 약 7dp)
  static const double _dotWidth = 14;

  /// 기기 「동작 줄이기」
  bool _still = false;

  /// 지금 줌에서 1dp 의 미터
  double _metersPerDp = 0;

  /// 그 원정 · 심부름을 간 펫 종류 (정령이면 null)
  PetSpecies? _speciesOf(AppController c, Expedition ex) {
    if (ex.petUid == null) return null;
    for (final p in c.pets.pets) {
      if (p.uid == ex.petUid) return p.species;
    }
    return null;
  }

  /// #598 펫 심부름 길인지
  static bool _isFetch(Expedition ex) => ex.spawnId.startsWith('fetch:');

  /// 심부름 펫 · 고리를 누르면 「가지러 가는 중」 창 (물건을 눌렀을 때와 같은 창)
  void _fetchTapped(Expedition ex) {
    if (!mounted) return;
    final c = widget.controller;
    final id = ex.spawnId.substring('fetch:'.length);
    // 묶음 115 떠돌이 상인에게 사러 간 펫 → 상인 창 (상인이 떠났으면 알림)
    if (id.startsWith(FetchTrip.merchantPrefix)) {
      if (c.merchantHere) {
        showMerchantSheet(context, c);
      } else {
        showTopNotice(context, '${ex.petName ?? c.firstSpiritName}가 상인에게서 산 것을 가지고 돌아오는 중이에요');
      }
      return;
    }
    final spot = c.harvestSpots.where((h) => h.id == id).firstOrNull ??
        HarvestSpot(id: id, kind: HarvestKind.relic, point: GeoPoint(ex.lat, ex.lng));
    showHarvestSheet(context, c, spot);
  }

  /// 남은 길 좌표. 발자국이 흘러가 보이게 [_frame] 에 따라 앞을 조금씩 건너뛴다
  List<NLatLng>? _routeCoords(Expedition ex, DateTime now) {
    var skip = 0.0;
    if (!_still && _metersPerDp > 0 && ex.distanceM > 0) {
      skip = (_frame % 3) / 3 * _stepGap * _metersPerDp / ex.distanceM;
    }
    final pts = ex.remainingAt(now, skip: skip);
    if (pts.length < 2) return null;
    final a = pts.first, b = pts.last;
    if ((a.$1 - b.$1).abs() < 1e-6 && (a.$2 - b.$2).abs() < 1e-6) return null;
    return [for (final p in pts) NLatLng(p.$1, p.$2)];
  }

  void _targetTapped(Expedition ex) {
    if (!mounted) return;
    final c = widget.controller;
    final who = josa(ex.petName ?? c.firstSpiritName, '이/가');
    final going = ex.goingAt(c.now);
    final end = going ? ex.arriveAt : ex.returnAt;
    final m = math.max(1, (end.difference(c.now).inSeconds + 59) ~/ 60);
    showTopNotice(context,
        going ? '$who 가는 중이에요 · $m분' : '$who 돌아오는 중이에요 · $m분');
  }

  /// 원정 가는 정령·펫 그림 (오른쪽을 보는 그림)
  String _walkerAsset(AppController c, Expedition ex) => ex.petUid == null
      ? spiritAsset(c.profile.spiritKind)
      : _petMapAsset(c, ex);

  /// 왼쪽으로 갈 때 쓰는 좌우 뒤집은 그림 (없으면 그대로)
  String _flipped(String asset) {
    final f = asset.replaceFirst('.webp', '_flip.webp');
    return (_assets ?? const <String>{}).contains(f) ? f : asset;
  }

  /// 코드로 좌우를 뒤집은 그림 (그림마다 한 번 만들어 둔다)
  static final Map<String, NOverlayImage> _flipCache = {};

  Future<NOverlayImage?> _flipImage(String asset) async {
    final hit = _flipCache[asset];
    if (hit != null) return hit;
    try {
      final data = await rootBundle.load(asset);
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      final src = (await codec.getNextFrame()).image;
      final rec = ui.PictureRecorder();
      Canvas(rec)
        ..translate(src.width.toDouble(), 0)
        ..scale(-1, 1)
        ..drawImage(src, Offset.zero, Paint());
      final out = await rec.endRecording().toImage(src.width, src.height);
      final bytes = await out.toByteData(format: ui.ImageByteFormat.png);
      if (bytes == null) return null;
      final img = await NOverlayImage.fromByteArray(bytes.buffer.asUint8List());
      _flipCache[asset] = img;
      return img;
    } catch (_) {
      return null;
    }
  }

  /// 마리마다 지금 왼쪽을 보고 있는지
  final Map<int, bool> _facingLeft = {};

  void _startAnim() {
    _anim?.cancel();
    _anim = Timer.periodic(const Duration(milliseconds: 200), (_) => _animate());
  }

  /// 펫이 둥실둥실 떠다니며 가는 방향으로 살짝 기운다. 0.6초마다 발자국이 흐른다.
  void _animate() {
    if (!mounted || _map == null) return;
    final c = widget.controller;
    final actives = [...c.activeExpeditions, ...c.fetchPaths];
    if (actives.isEmpty) {
      _anim?.cancel();
      _anim = null;
      return;
    }
    final now = c.now;
    final ms = DateTime.now().millisecondsSinceEpoch;
    try {
      for (var i = 0; i < actives.length; i++) {
        final m = _petMarkers[i];
        if (m == null) continue;
        final ex = actives[i];
        final p = ex.positionAt(now);
        m.setPosition(NLatLng(p.$1, p.$2));
        if (_still) continue;
        final ahead = ex.positionAt(now.add(const Duration(seconds: 20)));
        final dx = (ahead.$2 - p.$2) * 0.8;
        final dy = ahead.$1 - p.$1;
        final moving = dx.abs() + dy.abs() > 1e-7;
        // 마리마다 박자가 조금씩 다르게. 멈춰 있으면 천천히 오르내림
        // 나는 펫은 더 높이 · 빠르게 날갯짓
        final sky = ex.sky && moving;
        final phase = (ms / (sky ? 1000 : moving ? 1300 : 2600)) * 2 * math.pi + i * 1.7;
        final lift = (sky ? 0.35 : moving ? 0.10 : 0.06) * (1 + math.sin(phase)) / 2 +
            (sky ? 0.25 : 0);
        m.setAnchor(NPoint(0.5, 1 + lift));
        // 돌리지 않고 똑바로 선 채, 방향은 좌우 뒤집기로만
        if (moving && dx.abs() > 1e-7) {
          final left = dx < 0;
          if (_facingLeft[i] != left) {
            _facingLeft[i] = left;
            final base = _walkerAsset(c, ex);
            final flip = _flipped(base);
            if (!left || flip != base) {
              m.setIcon(NOverlayImage.fromAssetImage(left ? flip : base));
            } else {
              // _flip 그림이 없으면 코드로 좌우를 뒤집는다 (희귀 펫 메달 등)
              unawaited(_flipImage(base).then((img) {
                if (img == null || _facingLeft[i] != true || _petMarkers[i] != m) {
                  return;
                }
                try {
                  m.setIcon(img);
                } catch (_) {}
              }));
            }
          }
        }
        // 기울이지 않는다 (각도는 늘 0)
      }
      // 발자국 흐르기 (0.6초마다 한 칸의 1/3)
      if (!_still && ms ~/ 600 != _frame) {
        _frame = ms ~/ 600;
        for (var i = 0; i < actives.length; i++) {
          final r = _routes[i];
          final coords = _routeCoords(actives[i], now);
          if (r != null && coords != null) r.setCoords(coords);
        }
      }
    } catch (_) {
      // 지도에서 이미 빠진 표시
    }
    _maybeTalk(actives, now);
  }

  /// 1~2분에 한 번, 한 마리만 작은 말풍선
  void _maybeTalk(List<Expedition> actives, DateTime now) {
    final wall = DateTime.now();
    final next = _nextTalk ??= wall.add(const Duration(seconds: 20));
    if (wall.isBefore(next) || _petMarkers.isEmpty) return;
    _nextTalk = wall.add(ExpeditionTalkRules.nextGap(_rng));
    final i = _talkTurn++ % actives.length;
    final m = _petMarkers[i];
    if (m == null) return;
    final ex = actives[i];
    if (_isFetch(ex)) return; // 심부름은 말풍선 없이
    final c = widget.controller;
    final going = ex.goingAt(now);
    final end = going ? ex.arriveAt : ex.returnAt;
    final t = ex.tAt(now);
    final id = Monsters.byName(ex.monster);
    PetSpecies? species;
    for (final p in c.pets.pets) {
      if (p.uid == ex.petUid) species = p.species;
    }
    final line = ExpeditionTalkRules.line(
      rng: _rng,
      going: going,
      progress: going ? t : 1 - t,
      minutesLeft: end.difference(now).inMinutes,
      monster: id == null ? '몬스터' : Monsters.info(id).name,
      hour: now.hour,
      species: species,
    );
    try {
      _talkOpen?.close();
      final win = NInfoWindow.onMarker(id: 'talk', text: line);
      _talkOpen = win;
      m.openInfoWindow(win);
      Timer(ExpeditionTalkRules.showFor, () {
        try {
          if (_talkOpen == win) {
            win.close();
            _talkOpen = null;
          }
        } catch (_) {}
      });
    } catch (_) {}
  }

  Future<void> _updateScale() async {
    final map = _map;
    if (map == null) return;
    try {
      final cam = await map.getCameraPosition();
      // 줌 z 에서 1dp 의 미터 (256dp 타일 기준)
      _metersPerDp = 156543.03392 *
          math.cos(cam.target.latitude * math.pi / 180) /
          math.pow(2, cam.zoom);
    } catch (_) {}
  }

  @override
  void dispose() {
    _anim?.cancel();
    super.dispose();
  }

  // ───────────── 아이콘 크기: 확대·축소에 따라, 최소·최대 사이

  final List<(NMarker, Size, bool)> _sized = [];
  double _scale = -1;

  /// 줌 15에서 1배, 한 단계마다 √2배. 0.55~1.15 사이.
  static double scaleAt(double zoom) =>
      math.pow(2, (zoom - 15) / 2).toDouble().clamp(0.55, 1.15);

  NMarker _monster(AppController c, FieldSpawn spawn, GeoPoint? me) {
    // 안내·튜토리얼 몬스터는 제 그림(하늘 슬라임)으로 크게, 맨 위에
    // 자리 한가운데에 (밝게 비추는 원이 정확히 몬스터를 감싸게)
    final guide = c.guideMapTarget?.id == spawn.id;
    // 먼 눈을 쓰는 동안 희귀·전설 몬스터는 크게, 맨 위에, 멀리서도
    final spotted = c.spotsSpecial(spawn);
    // 기본 40 → 60 (1.5배). 희귀 이상 수식어는 조금 더 크게
    final base = guide
        ? 84.0
        : spotted
            ? 92.0
        : spawn.modifiers.isEmpty
            ? 60.0
            : spawn.grade.index >= ModGrade.rare.index
                ? 70.0
                : 64.0;
    final m = NMarker(
      id: 'monster_${spawn.id}',
      position: _ll(spawn.point),
      icon: guide
          ? NOverlayImage.fromAssetImage(spawn.info.asset)
          : const NOverlayImage.fromAssetImage('assets/images/map_monster.webp'),
      anchor: guide ? const NPoint(0.5, 0.5) : const NPoint(0.5, 1),
      size: Size(base, base),
      // 수식어 이름표가 지도 장소 이름과 겹치면 지도 이름을 비킨다
      isHideCollidedSymbols: spawn.modifiers.isNotEmpty,
      caption: spawn.modifiers.isEmpty
          ? null
          : NOverlayCaption(
              text: spawn.modifiers
                  .map((m) => ModifierRules.info(m).name)
                  .join(' '),
              color: modGradeColor(spawn.grade),
              haloColor: AppColors.abyss,
              textSize: spotted ? 15 : 12,
            ),
    )..setOnTapListener((_) {
        if (mounted) showSpawnSheet(context, c, spawn);
      });
    if (guide) m.setGlobalZIndex(260000);
    if (spotted && !guide) m.setGlobalZIndex(250000);
    // 지도를 축소하면 먼 몬스터는 숨기고 가까운 몬스터 위주로
    if (me != null && !spotted) {
      final d = spawn.point.distanceTo(me);
      if (d > 1800) {
        m.setMinZoom(14.5);
      } else if (d > 900) {
        m.setMinZoom(13.5);
      }
    }
    _sized.add((m, Size(base, base), false));
    return m;
  }

  NMarker _harvest(AppController c, HarvestSpot h) {
    // 안내 중인 꽃은 크게, 맨 위에, 자리 한가운데에 (빛나는 원이 정확히 감싸게)
    final guide = c.guideMapTarget?.id == h.id;
    final base = guide ? 64.0 : 42.0; // 30 → 42 (몬스터와 같은 비율)
    final m = NMarker(
      id: 'harvest_${h.id}',
      position: _ll(h.point),
      anchor: guide ? const NPoint(0.5, 0.5) : const NPoint(0.5, 1),
      icon: NOverlayImage.fromAssetImage(switch (c.regionOfSpot(h)) {
        // 등불 켠 지역 재료는 그 재료 그림
        final r? => 'assets/images/mat_${r.mapMat.name}.webp',
        null => c.isTreasure(h) ? 'assets/images/map_treasure.webp' : h.info.mapAsset,
      }),
      size: Size(base, base),
      caption: _dots(c.isTreasure(h) ? 0 : c.harvestCharges(h), 1),
    )..setOnTapListener((_) {
        if (mounted) showHarvestSheet(context, c, h);
      });
    if (guide) m.setGlobalZIndex(260000);
    _sized.add((m, Size(base, base), true));
    return m;
  }

  NOverlayCaption _dots(int n, double scale) => NOverlayCaption(
        text: '●' * n,
        textSize: 12 * scale,
        color: AppColors.goldBright,
        haloColor: AppColors.abyss,
      );

  /// 지금 줌에 맞춰 몬스터·채집 아이콘 크기를 바꾼다
  Future<void> _resize() async {
    final map = _map;
    if (map == null || _sized.isEmpty) return;
    double zoom;
    try {
      zoom = (await map.getCameraPosition()).zoom;
    } catch (_) {
      return;
    }
    final s = scaleAt(zoom);
    if ((s - _scale).abs() < 0.04) return;
    _scale = s;
    final c = widget.controller;
    for (final (m, base, harvest) in _sized) {
      try {
        m.setSize(Size(base.width * s, base.height * s));
        if (harvest) {
          final id = m.info.id.substring('harvest_'.length);
          final spot = c.harvestSpots.where((h) => h.id == id).firstOrNull;
          if (spot != null) {
            m.setCaption(
                _dots(c.isTreasure(spot) ? 0 : c.harvestCharges(spot), s));
          }
        }
      } catch (_) {
        // 지도에서 이미 빠진 아이콘
      }
    }
  }

  // ───────────── 가려진 몬스터 표시

  List<_EdgeMark> _edges = const [];
  Size _size = Size.zero;

  /// 화면 밖이나 위 패널·아래 카드 뒤에 있는 가까운 몬스터를 찾는다
  Future<void> _findHidden() async {
    final map = _map;
    final c = widget.controller;
    final from = c.lastFix?.point;
    if (map == null || from == null || _size == Size.zero) return;
    final near = [
      for (final s in c.todaySpawns)
        if (s.point.distanceTo(from) <= 1500) s,
    ]..sort((a, b) =>
        a.point.distanceTo(from).compareTo(b.point.distanceTo(from)));
    final safe = Rect.fromLTRB(
        24, widget.safeTop + 22, _size.width - 24, _size.height - widget.safeBottom - 22);
    if (safe.height < 60) return;
    final marks = <_EdgeMark>[];
    try {
      for (final s in near.take(20)) {
        final pt = await map.latLngToScreenLocation(_ll(s.point));
        final p = Offset(pt.x, pt.y);
        if (safe.contains(p)) continue;
        var at = Offset(p.dx.clamp(safe.left, safe.right),
            p.dy.clamp(safe.top, safe.bottom));
        // NAVER 로고·축척·내 위치 버튼 자리(왼쪽 아래)는 비킨다
        final ui = _mapUiZone();
        if (ui.contains(at)) {
          at = at.dy >= safe.bottom - 1
              ? Offset(ui.right, at.dy) // 아래 가장자리 → 오른쪽으로
              : Offset(at.dx, ui.top); // 왼쪽 가장자리 → 위로
          if (!safe.inflate(1).contains(at)) continue;
        }
        final dir = p - at;
        marks.add(_EdgeMark(s, at, dir.direction));
        if (marks.length >= 5) break;
      }
    } catch (_) {
      return;
    }
    if (mounted) setState(() => _edges = marks);
  }

  /// 지도 UI(NAVER 로고·축척·내 위치 버튼)가 있는 왼쪽 아래 자리.
  /// 가장자리 표시(반지름 22)가 겹치지 않게 넉넉히 잡는다.
  Rect _mapUiZone() {
    final bottom = _size.height - widget.safeBottom;
    // 로고 여백 16 + 로고 17 + 12 + 내 위치 버튼 44 + 여유
    return Rect.fromLTRB(-30, bottom - 16 - 17 - 12 - 44 - 30, 12 + 48 + 16 + 110 + 26,
        _size.height + 30);
  }

  Future<void> _focus(FieldSpawn s) async {
    final map = _map;
    if (map == null) return;
    await map.updateCamera(NCameraUpdate.scrollAndZoomTo(target: _ll(s.point)));
  }

  @override
  Widget build(BuildContext context) {
    final center = widget.controller.lastFix?.point ??
        widget.controller.fallbackCenter ??
        widget.controller.area.bounds.center;
    _still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return LayoutBuilder(builder: (context, box) {
      _size = box.biggest;
      return Stack(children: [
        Positioned.fill(
          child: NaverMap(
            options: NaverMapViewOptions(
              initialCameraPosition:
                  NCameraPosition(target: _ll(center), zoom: 15),
              locationButtonEnable: true,
              // 내 위치 버튼·NAVER 로고·축척이 위아래 띠·카드에
              // 가려지지 않게, 가려지는 높이만큼 지도 여백을 둔다
              contentPadding: EdgeInsets.only(
                  top: widget.safeTop, bottom: widget.safeBottom),
            ),
            onMapTapped: (_, __) => widget.onUserMove?.call(),
            onMapReady: (map) {
              _map = map;
              _drawnSpawns = -1;
              _redraw().then((_) => _focusRequested());
            },
            // 지도를 움직이는 동안에는 가장자리 표시를 숨긴다 (11-11: 화면에 붙어
            // 따라다니는 몬스터처럼 보였다). 멈추면 다시 찾는다.
            onCameraChange: (reason, _) {
              if (_edges.isNotEmpty && mounted) setState(() => _edges = const []);
              if (reason == NCameraUpdateReason.gesture) widget.onUserMove?.call();
            },
            onCameraIdle: () async {
              await _updateScale();
              await _resize();
              await _findHidden();
              await _publishTutorialTarget();
            },
          ),
        ),
        for (final e in _edges)
          Positioned(
            left: e.at.dx - 22,
            top: e.at.dy - 22,
            child: _EdgeChip(mark: e, onTap: () => _focus(e.spawn)),
          ),
      ]);
    });
  }
}

/// 가려진 몬스터 하나: 그 몬스터 쪽 가장자리에 둔다
class _EdgeMark {
  const _EdgeMark(this.spawn, this.at, this.angle);
  final FieldSpawn spawn;
  final Offset at;

  /// 몬스터가 있는 쪽 (라디안)
  final double angle;
}

class _EdgeChip extends StatelessWidget {
  const _EdgeChip({required this.mark, required this.onTap});

  final _EdgeMark mark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = mark.spawn.modifiers.isEmpty
        ? AppColors.gold
        : modGradeColor(mark.spawn.grade);
    // 지도 위 몬스터와 헷갈리지 않게: 작고 반투명한 원 + 큰 방향 화살표
    return GestureDetector(
      onTap: onTap,
      child: Opacity(
        opacity: 0.85,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Stack(alignment: Alignment.center, children: [
            Transform.rotate(
              angle: mark.angle,
              child: Align(
                alignment: Alignment.centerRight,
                child: Icon(Icons.play_arrow_rounded, size: 22, color: color),
              ),
            ),
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xCC0B0D26),
                border: Border.all(color: color, width: 1.2),
              ),
              child: ClipOval(
                  child: MonsterPicture(monster: mark.spawn.monster, size: 22)),
            ),
          ]),
        ),
      ),
    );
  }
}
