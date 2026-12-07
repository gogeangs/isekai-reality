/// 훈련장 기록 . 따로 저장한다 ('training').
class TrainingState {
  const TrainingState({
    this.dailyDay,
    this.trialDay,
    this.trialWeek,
    this.trialBest = 0,
    this.trialMarks = const [],
    this.trialEver = 0,
    this.petUid,
    this.petEnd,
    this.petDay,
    this.practiceBest = const {},
    this.allyEnds = const {},
    this.allyDay,
    this.allyStarts = 0,
  });

  /// #557 동료 훈련: 훈련 중(또는 끝나고 아직 안 받은) 동료 id → 끝나는 때
  final Map<String, DateTime> allyEnds;

  /// 동료 훈련을 시작한 날 · 그날 시작한 수
  final String? allyDay;
  final int allyStarts;

  /// 허수아비(종류 · 속성)마다 가장 높은 1초당 피해 (10초 넘게 친 판만)
  final Map<String, int> practiceBest;

  /// 하루 훈련을 한 날 ('yyyy-mm-dd')
  final String? dailyDay;

  /// 시련에 도전한 날
  final String? trialDay;

  /// 이번 주 (월요일 'yyyy-mm-dd') · 이번 주 최고 판 · 이번 주 받은 보상 판
  final String? trialWeek;
  final int trialBest;
  final List<int> trialMarks;

  /// 지금까지 가장 많이 넘긴 판
  final int trialEver;

  /// 훈련 중인 펫 · 끝나는 때 · 맡긴 날
  final String? petUid;
  final DateTime? petEnd;
  final String? petDay;

  TrainingState copyWith({
    String? dailyDay,
    String? trialDay,
    String? trialWeek,
    int? trialBest,
    List<int>? trialMarks,
    int? trialEver,
    String? petUid,
    DateTime? petEnd,
    String? petDay,
    bool clearPet = false,
    Map<String, int>? practiceBest,
    Map<String, DateTime>? allyEnds,
    String? allyDay,
    int? allyStarts,
  }) =>
      TrainingState(
        dailyDay: dailyDay ?? this.dailyDay,
        trialDay: trialDay ?? this.trialDay,
        trialWeek: trialWeek ?? this.trialWeek,
        trialBest: trialBest ?? this.trialBest,
        trialMarks: trialMarks ?? this.trialMarks,
        trialEver: trialEver ?? this.trialEver,
        petUid: clearPet ? null : petUid ?? this.petUid,
        petEnd: clearPet ? null : petEnd ?? this.petEnd,
        petDay: petDay ?? this.petDay,
        practiceBest: practiceBest ?? this.practiceBest,
        allyEnds: allyEnds ?? this.allyEnds,
        allyDay: allyDay ?? this.allyDay,
        allyStarts: allyStarts ?? this.allyStarts,
      );

  Map<String, dynamic> toJson() => {
        'v': 1,
        if (dailyDay != null) 'daily': dailyDay,
        if (trialDay != null) 'trialDay': trialDay,
        if (trialWeek != null) 'week': trialWeek,
        'best': trialBest,
        'marks': trialMarks,
        'ever': trialEver,
        if (petUid != null) 'pet': petUid,
        if (petEnd != null) 'petEnd': petEnd!.toIso8601String(),
        if (petDay != null) 'petDay': petDay,
        if (practiceBest.isNotEmpty) 'practiceBest': practiceBest,
        if (allyEnds.isNotEmpty) 'allyEnds': {for (final e in allyEnds.entries) e.key: e.value.toIso8601String()},
        if (allyDay != null) 'allyDay': allyDay,
        if (allyStarts > 0) 'allyStarts': allyStarts,
      };

  factory TrainingState.fromJson(Map<String, dynamic> j) => TrainingState(
        dailyDay: j['daily'] as String?,
        trialDay: j['trialDay'] as String?,
        trialWeek: j['week'] as String?,
        trialBest: ((j['best'] as num?) ?? 0).toInt(),
        trialMarks: [
          for (final x in (j['marks'] as List?) ?? const [])
            if (x is num) x.toInt(),
        ],
        trialEver: ((j['ever'] as num?) ?? 0).toInt(),
        petUid: j['pet'] as String?,
        petEnd: DateTime.tryParse('${j['petEnd'] ?? ''}'),
        petDay: j['petDay'] as String?,
        practiceBest: {
          for (final e in ((j['practiceBest'] as Map?) ?? const {}).entries)
            if (e.value is num) '${e.key}': (e.value as num).toInt(),
        },
        allyEnds: {
          for (final e in ((j['allyEnds'] as Map?) ?? const {}).entries)
            if (DateTime.tryParse('${e.value}') case final t?) '${e.key}': t,
        },
        allyDay: j['allyDay'] as String?,
        allyStarts: ((j['allyStarts'] as num?) ?? 0).toInt(),
      );
}
