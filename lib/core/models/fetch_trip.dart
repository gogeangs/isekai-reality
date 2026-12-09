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
  });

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
    );
  }

  static List<FetchTrip> listFromJson(Map<String, dynamic> j) => [
        for (final x in (j['list'] as List?) ?? const [])
          if (x is Map)
            if (FetchTrip.fromJson(Map<String, dynamic>.from(x)) case final t?) t,
      ];
}
