/// 가방 확장 (11-11 #48). 예전에 5칸 묶음으로 늘린 횟수, 한 칸씩 연 칸(묶음 15 #106),
/// 다른 방법(보상 등)으로 늘린 칸을 따로 둔다. 이미 연 칸은 그대로 남는다.
class BagState {
  const BagState(
      {this.goldExpansions = 0,
      this.extraSlots = 0,
      this.singleSlots = 0,
      this.hold = const {},
      this.order = const {}});

  /// 예전에 금화로 늘린 횟수 (한 번에 5칸)
  final int goldExpansions;

  /// 금화 말고 다른 방법으로 늘린 칸
  final int extraSlots;

  /// 한 칸씩 연 칸 (금화 또는 광고)
  final int singleSlots;

  /// 묶음 47 #240의 예전 「가방이 가득 찼어요」 창에 맡겨 둔 것 (우편 선물과 같은 키).
  /// 묶음 91 #454: 창이 없어져 켤 때 한 번 우편함으로 옮기고 비운다
  final Map<String, int> hold;

  /// 묶음 91 #454: 가방 칸 열쇠마다 얻은 차례 (클수록 최근). 칸을 넘으면 최근 것부터 우편함으로
  final Map<String, int> order;

  BagState copyWith(
          {int? goldExpansions,
          int? extraSlots,
          int? singleSlots,
          Map<String, int>? hold,
          Map<String, int>? order}) =>
      BagState(
        goldExpansions: goldExpansions ?? this.goldExpansions,
        extraSlots: extraSlots ?? this.extraSlots,
        singleSlots: singleSlots ?? this.singleSlots,
        hold: hold ?? this.hold,
        order: order ?? this.order,
      );

  Map<String, dynamic> toJson() => {
        'goldExpansions': goldExpansions,
        'extraSlots': extraSlots,
        'singleSlots': singleSlots,
        if (hold.isNotEmpty) 'hold': hold,
        if (order.isNotEmpty) 'order': order,
      };

  factory BagState.fromJson(Map<String, dynamic> j) => BagState(
        goldExpansions: (j['goldExpansions'] as num?)?.toInt() ?? 0,
        extraSlots: (j['extraSlots'] as num?)?.toInt() ?? 0,
        singleSlots: (j['singleSlots'] as num?)?.toInt() ?? 0,
        hold: {
          for (final e in ((j['hold'] as Map?) ?? const {}).entries)
            if (e.value is num && (e.value as num) > 0)
              e.key as String: (e.value as num).toInt(),
        },
        order: {
          for (final e in ((j['order'] as Map?) ?? const {}).entries)
            if (e.value is num) '${e.key}': (e.value as num).toInt(),
        },
      );
}
