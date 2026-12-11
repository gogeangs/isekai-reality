/// 걸음 주머니 · 길가의 발견 · 떠돌이 상인 . 따로 저장한다 ('gather').
class GatherState {
  const GatherState({
    this.pouches = 0,
    this.day,
    this.pouchesGiven = 0,
    this.stepsChecked = 0,
    this.findsToday = 0,
    this.merchantToday = 0,
    this.findUntil,
    this.merchantUntil,
    this.offers = const {},
    this.notify = true,
    this.meets = 0,
    this.requestMat,
    this.requestTarget = 0,
    this.requestLevel = 1,
    this.requestDoneMeet = 0,
    this.merchantLat,
    this.merchantLng,
    this.sold = const [],
  });

  /// 떠돌이 상인이 선 자리 (지도에 보인다)
  final double? merchantLat;
  final double? merchantLng;

  /// 이번 상인에게서 이미 산 것 (재료 이름, 레시피 쪽지는 'note'). 「팔렸어요」로 보인다.
  final List<String> sold;

  /// 가방의 걸음 주머니 수
  final int pouches;

  /// 아래 수를 센 날 ('yyyy-mm-dd')
  final String? day;
  final int pouchesGiven;

  /// 무작위 이벤트를 굴린 걸음 (그날)
  final int stepsChecked;
  final int findsToday;
  final int merchantToday;

  /// 길가의 발견: 이때까지 열어야 받는다 (없으면 null)
  final DateTime? findUntil;

  /// 떠돌이 상인: 이때까지만 판다
  final DateTime? merchantUntil;

  /// 상인이 파는 것 → 금화 (재료 이름 · 특별한 물건은 'sp:종류[:재료]' — [MerchantRules.specialKey])
  final Map<String, int> offers;

  /// 묶음 115 상인을 만난 횟수 (상인이 올 때마다 +1)
  final int meets;

  /// 상인의 부탁 (한 번에 하나 · 다음 만남까지 이어짐). 재료 이름 · 수 · 생길 때 레벨
  final String? requestMat;
  final int requestTarget;
  final int requestLevel;

  /// 부탁을 건넨 만남 (그 만남에는 새 부탁이 생기지 않음)
  final int requestDoneMeet;

  /// 걸을 때 알림 (설정)
  final bool notify;

  GatherState copyWith({
    int? pouches,
    String? day,
    int? pouchesGiven,
    int? stepsChecked,
    int? findsToday,
    int? merchantToday,
    DateTime? findUntil,
    bool clearFind = false,
    DateTime? merchantUntil,
    bool clearMerchant = false,
    Map<String, int>? offers,
    bool? notify,
    int? meets,
    String? requestMat,
    bool clearRequest = false,
    int? requestTarget,
    int? requestLevel,
    int? requestDoneMeet,
    double? merchantLat,
    double? merchantLng,
    List<String>? sold,
  }) =>
      GatherState(
        pouches: pouches ?? this.pouches,
        day: day ?? this.day,
        pouchesGiven: pouchesGiven ?? this.pouchesGiven,
        stepsChecked: stepsChecked ?? this.stepsChecked,
        findsToday: findsToday ?? this.findsToday,
        merchantToday: merchantToday ?? this.merchantToday,
        findUntil: clearFind ? null : (findUntil ?? this.findUntil),
        merchantUntil:
            clearMerchant ? null : (merchantUntil ?? this.merchantUntil),
        offers: offers ?? this.offers,
        notify: notify ?? this.notify,
        meets: meets ?? this.meets,
        requestMat: clearRequest ? null : (requestMat ?? this.requestMat),
        requestTarget: clearRequest ? 0 : (requestTarget ?? this.requestTarget),
        requestLevel: requestLevel ?? this.requestLevel,
        requestDoneMeet: requestDoneMeet ?? this.requestDoneMeet,
        merchantLat: merchantLat ?? this.merchantLat,
        merchantLng: merchantLng ?? this.merchantLng,
        sold: sold ?? this.sold,
      );

  Map<String, dynamic> toJson() => {
        'pouches': pouches,
        if (day != null) 'day': day,
        'pouchesGiven': pouchesGiven,
        'stepsChecked': stepsChecked,
        'findsToday': findsToday,
        'merchantToday': merchantToday,
        if (findUntil != null) 'findUntil': findUntil!.toIso8601String(),
        if (merchantUntil != null)
          'merchantUntil': merchantUntil!.toIso8601String(),
        'offers': offers,
        'notify': notify,
        if (meets > 0) 'meets': meets,
        if (requestMat != null) 'reqMat': requestMat,
        if (requestTarget > 0) 'reqN': requestTarget,
        if (requestLevel > 1) 'reqLv': requestLevel,
        if (requestDoneMeet > 0) 'reqDone': requestDoneMeet,
        if (merchantLat != null) 'merchantLat': merchantLat,
        if (merchantLng != null) 'merchantLng': merchantLng,
        if (sold.isNotEmpty) 'sold': sold,
      };

  factory GatherState.fromJson(Map<String, dynamic> j) => GatherState(
        pouches: (j['pouches'] as num?)?.toInt() ?? 0,
        day: j['day'] as String?,
        pouchesGiven: (j['pouchesGiven'] as num?)?.toInt() ?? 0,
        stepsChecked: (j['stepsChecked'] as num?)?.toInt() ?? 0,
        findsToday: (j['findsToday'] as num?)?.toInt() ?? 0,
        merchantToday: (j['merchantToday'] as num?)?.toInt() ?? 0,
        findUntil: DateTime.tryParse(j['findUntil'] as String? ?? ''),
        merchantUntil: DateTime.tryParse(j['merchantUntil'] as String? ?? ''),
        offers: {
          for (final e in ((j['offers'] as Map?) ?? const {}).entries)
            e.key as String: (e.value as num).toInt(),
        },
        notify: j['notify'] as bool? ?? true,
        meets: (j['meets'] as num?)?.toInt() ?? 0,
        requestMat: j['reqMat'] as String?,
        requestTarget: (j['reqN'] as num?)?.toInt() ?? 0,
        requestLevel: (j['reqLv'] as num?)?.toInt() ?? 1,
        requestDoneMeet: (j['reqDone'] as num?)?.toInt() ?? 0,
        merchantLat: (j['merchantLat'] as num?)?.toDouble(),
        merchantLng: (j['merchantLng'] as num?)?.toDouble(),
        sold: [for (final x in (j['sold'] as List?) ?? const []) '$x'],
      );
}
