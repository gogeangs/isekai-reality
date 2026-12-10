/// 의뢰 게시판의 수시 의뢰 한 칸
class ErrandSlot {
  const ErrandSlot({
    this.templateId,
    this.accepted = false,
    this.baseline = 0,
    this.readyAt,
    this.level = 0,
    this.allies = const [],
    this.until,
  });

  /// #575 호위 의뢰: 보낸 동료 · 돌아오는 시각
  final List<String> allies;
  final DateTime? until;

  /// 수락할 때의 레벨 (#572 목표 수는 이 레벨로 정하고 뒤에 바뀌지 않음, 0 = 아직 안 받음)
  final int level;

  /// 올라온 의뢰 ([ErrandTemplate.id]). null 이면 빈 칸 (다음 의뢰를 기다림).
  final String? templateId;

  /// 수락했는지
  final bool accepted;

  /// 수락할 때의 진행 수 (이만큼 뺀 것이 진행)
  final int baseline;

  /// 빈 칸이면 새 의뢰가 올라오는 시각
  final DateTime? readyAt;

  bool get empty => templateId == null;

  Map<String, dynamic> toJson() => {
        'templateId': templateId,
        'accepted': accepted,
        'baseline': baseline,
        'readyAt': readyAt?.toIso8601String(),
        if (level > 0) 'level': level,
        if (allies.isNotEmpty) 'allies': allies,
        if (until != null) 'until': until!.toIso8601String(),
      };

  factory ErrandSlot.fromJson(Map<String, dynamic> j) => ErrandSlot(
        templateId: j['templateId'] as String?,
        accepted: j['accepted'] as bool? ?? false,
        baseline: (j['baseline'] as num?)?.toInt() ?? 0,
        readyAt: j['readyAt'] == null
            ? null
            : DateTime.tryParse(j['readyAt'] as String),
        level: (j['level'] as num?)?.toInt() ?? 0,
        allies: [for (final a in (j['allies'] as List?) ?? const []) '$a'],
        until: j['until'] is String ? DateTime.tryParse(j['until'] as String) : null,
      );
}

/// 의뢰 게시판 상태 (수시·긴급). 일일·주간은 하루 기록에서 계산한다.
/// 날짜가 바뀌면 처음부터 다시 시작한다.
class BoardState {
  const BoardState({
    this.day = '',
    this.slots = const [],
    this.doneToday = 0,
    this.seq = 0,
    this.urgentAccepted = false,
    this.urgentBaseline = 0,
    this.urgentLevel = 0,
    this.urgentDone = false,
    this.ambushGold = 0,
    this.ambushAllies = const [],
  });

  /// #580 호위에서 돌아오는 길 「습격!」 (이기면 받는 금화, 0 = 없음) · 함께 싸울 호위 동료.
  /// 날짜가 바뀌면(자정) 사라짐
  final int ambushGold;
  final List<String> ambushAllies;
  bool get ambush => ambushGold > 0;

  /// 이 상태의 날짜 ('2026-11-10')
  final String day;
  final List<ErrandSlot> slots;

  /// 오늘 끝낸 조합 의뢰 수 (#560 하루 한도 없음 · 세기만 함)
  final int doneToday;

  /// 오늘 올라온 수시 의뢰 수 (다음 의뢰를 고를 때 쓴다)
  final int seq;

  final bool urgentAccepted;
  final int urgentBaseline;

  /// 긴급 의뢰를 받은 때 레벨 (#572, 0 = 아직)
  final int urgentLevel;
  final bool urgentDone;

  BoardState copyWith({
    String? day,
    List<ErrandSlot>? slots,
    int? doneToday,
    int? seq,
    bool? urgentAccepted,
    int? urgentBaseline,
    int? urgentLevel,
    bool? urgentDone,
    int? ambushGold,
    List<String>? ambushAllies,
  }) =>
      BoardState(
        day: day ?? this.day,
        slots: slots ?? this.slots,
        doneToday: doneToday ?? this.doneToday,
        seq: seq ?? this.seq,
        urgentAccepted: urgentAccepted ?? this.urgentAccepted,
        urgentBaseline: urgentBaseline ?? this.urgentBaseline,
        urgentLevel: urgentLevel ?? this.urgentLevel,
        urgentDone: urgentDone ?? this.urgentDone,
        ambushGold: ambushGold ?? this.ambushGold,
        ambushAllies: ambushAllies ?? this.ambushAllies,
      );

  Map<String, dynamic> toJson() => {
        'day': day,
        'slots': [for (final s in slots) s.toJson()],
        'doneToday': doneToday,
        'seq': seq,
        'urgentAccepted': urgentAccepted,
        'urgentBaseline': urgentBaseline,
        if (urgentLevel > 0) 'urgentLevel': urgentLevel,
        'urgentDone': urgentDone,
        if (ambushGold > 0) 'ambushGold': ambushGold,
        if (ambushAllies.isNotEmpty) 'ambushAllies': ambushAllies,
      };

  factory BoardState.fromJson(Map<String, dynamic> j) => BoardState(
        day: j['day'] as String? ?? '',
        slots: [
          for (final s in (j['slots'] as List?) ?? const [])
            ErrandSlot.fromJson(Map<String, dynamic>.from(s as Map)),
        ],
        doneToday: (j['doneToday'] as num?)?.toInt() ?? 0,
        seq: (j['seq'] as num?)?.toInt() ?? 0,
        urgentAccepted: j['urgentAccepted'] as bool? ?? false,
        urgentBaseline: (j['urgentBaseline'] as num?)?.toInt() ?? 0,
        urgentLevel: (j['urgentLevel'] as num?)?.toInt() ?? 0,
        urgentDone: j['urgentDone'] as bool? ?? false,
        ambushGold: (j['ambushGold'] as num?)?.toInt() ?? 0,
        ambushAllies: [for (final a in (j['ambushAllies'] as List?) ?? const []) '$a'],
      );
}
