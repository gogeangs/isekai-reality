import 'vitals.dart';

/// #576 지도에 떨어진 물건(지역 재료 · 숨은 보물 상자)을 펫이 가져오는 짧은 원정 (싸움 없음)
class FetchTrip {
  const FetchTrip({
    required this.spotId,
    required this.petUid,
    required this.petName,
    required this.lat,
    required this.lng,
    required this.startedAt,
    required this.returnAt,
    this.mpCost = 0,
    this.adUsed = false,
    this.fromLat,
    this.fromLng,
    this.route = const [],
    this.sky = false,
    this.distanceM = 0,
    this.buys = const {},
  });

  /// 묶음 115 떠돌이 상인에게 사러 간 것 (상인 키 → 먼저 낸 금화). 비어 있으면 줍기 · 상자 심부름
  final Map<String, int> buys;

  /// 상인 심부름 자리 id 앞머리 ('merchant:<만남>')
  static const String merchantPrefix = 'merchant:';
  bool get toMerchant => spotId.startsWith(merchantPrefix);

  /// #598 떠난 자리 (보낼 때 내 위치 · 옛 기록은 없음 → 지금 내 자리에서 떠난 것으로)
  final double? fromLat;
  final double? fromLng;

  /// 걷는 펫이 따라간 길 (길 찾기 · 곧은 길이면 비어 있음) · 나는 펫
  final List<(double, double)> route;
  final bool sky;
  final double distanceM;

  /// 가져올 자리 ([HarvestSpot.id], 'a3mat-…' · 'sky-chest-…')
  final String spotId;
  final String petUid;
  final String petName;
  final double lat;
  final double lng;
  final DateTime startedAt;
  final DateTime returnAt;
  final int mpCost;

  /// 광고로 바로 돌아오기를 썼는지 (한 번에 한 번)
  final bool adUsed;

  bool back(DateTime now) => !now.isBefore(returnAt);

  FetchTrip copyWith({DateTime? returnAt, bool? adUsed}) => FetchTrip(
        spotId: spotId,
        petUid: petUid,
        petName: petName,
        lat: lat,
        lng: lng,
        startedAt: startedAt,
        returnAt: returnAt ?? this.returnAt,
        mpCost: mpCost,
        adUsed: adUsed ?? this.adUsed,
        fromLat: fromLat,
        fromLng: fromLng,
        route: route,
        sky: sky,
        distanceM: distanceM,
        buys: buys,
      );

  /// 물건에 닿는 때 (다녀오는 시간의 절반)
  DateTime get arriveAt => startedAt.add(returnAt.difference(startedAt) ~/ 2);

  /// 지도에 그리는 길 (원정과 같은 모양 · 앞 절반은 물건 쪽, 뒤 절반은 떠난 자리로 같은 길을 되짚음).
  /// 떠난 자리가 없는 옛 기록은 [fromLat] · [fromLng] 대신 지금 내 자리
  Expedition asPath({double? nowLat, double? nowLng}) => Expedition(
        spawnId: 'fetch:$spotId',
        monster: '',
        lat: lat,
        lng: lng,
        fromLat: fromLat ?? nowLat,
        fromLng: fromLng ?? nowLng,
        distanceM: distanceM,
        mpCost: mpCost,
        startedAt: startedAt,
        arriveAt: arriveAt,
        returnAt: returnAt,
        route: route,
        // 정령(이별 전)은 펫 uid 없이 ('')
        petUid: petUid.isEmpty ? null : petUid,
        petName: petUid.isEmpty ? null : petName,
        sky: sky,
      );

  Map<String, dynamic> toJson() => {
        'spotId': spotId,
        'petUid': petUid,
        'petName': petName,
        'lat': lat,
        'lng': lng,
        'startedAt': startedAt.toIso8601String(),
        'returnAt': returnAt.toIso8601String(),
        'mpCost': mpCost,
        if (adUsed) 'adUsed': true,
        if (fromLat != null) 'fromLat': fromLat,
        if (fromLng != null) 'fromLng': fromLng,
        if (route.isNotEmpty) 'route': [for (final p in route) [p.$1, p.$2]],
        if (sky) 'sky': true,
        if (distanceM > 0) 'dist': distanceM,
        if (buys.isNotEmpty) 'buys': buys,
      };

  static FetchTrip? fromJson(Map<String, dynamic> j) {
    final s = j['startedAt'], r = j['returnAt'];
    if (j['spotId'] is! String || j['petUid'] is! String || s is! String || r is! String) return null;
    final a = DateTime.tryParse(s), b = DateTime.tryParse(r);
    if (a == null || b == null) return null;
    return FetchTrip(
      spotId: j['spotId'] as String,
      petUid: j['petUid'] as String,
      petName: j['petName'] as String? ?? '',
      lat: (j['lat'] as num?)?.toDouble() ?? 0,
      lng: (j['lng'] as num?)?.toDouble() ?? 0,
      startedAt: a,
      returnAt: b,
      mpCost: (j['mpCost'] as num?)?.toInt() ?? 0,
      adUsed: j['adUsed'] == true,
      fromLat: (j['fromLat'] as num?)?.toDouble(),
      fromLng: (j['fromLng'] as num?)?.toDouble(),
      route: [
        for (final p in (j['route'] as List?) ?? const [])
          if (p is List && p.length == 2 && p[0] is num && p[1] is num) ((p[0] as num).toDouble(), (p[1] as num).toDouble()),
      ],
      sky: j['sky'] == true,
      distanceM: (j['dist'] as num?)?.toDouble() ?? 0,
      buys: {
        for (final e in ((j['buys'] as Map?) ?? const {}).entries)
          if (e.value is num) '${e.key}': (e.value as num).toInt(),
      },
    );
  }

  static List<FetchTrip> listFromJson(Map<String, dynamic> j) => [
        for (final x in (j['list'] as List?) ?? const [])
          if (x is Map)
            if (FetchTrip.fromJson(Map<String, dynamic>.from(x)) case final t?) t,
      ];
}
