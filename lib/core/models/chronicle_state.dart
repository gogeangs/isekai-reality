/// 묶음 102 #531: 에르바르드 연대기 기록. 따로 저장한다 ('chron'). 없으면 처음부터.
class ChronicleState {
  const ChronicleState({
    this.part = 0,
    this.chapter = 1,
    this.chapterSteps = 0,
    this.seen = const {},
    this.given = const {},
    this.wins = const {},
    this.done = const [],
    this.pieces = 0,
    this.ledger = false,
    this.ledgerRead = false,
  });

  /// 지금 편 (0이면 아직 열지 않음)
  final int part;

  /// 지금 장 (1~3)
  final int chapter;

  /// 장을 연 때의 모든 걸음 (장을 연 뒤 걸음 = 지금 - 이 값)
  final int chapterSteps;

  /// 본 장면 id
  final Set<String> seen;

  /// 이번 장에 건넨 것 (건네기 키 → 개수)
  final Map<String, int> given;

  /// 이번 장에 깬 자리 (싸움 키 → 자리 비트)
  final Map<String, int> wins;

  /// 끝낸 편
  final List<int> done;

  /// 모은 장부 조각 (2편)
  final int pieces;

  /// 「흑등의 장부」를 가졌는지 · 읽어 봤는지
  final bool ledger;
  final bool ledgerRead;

  bool has(String id) => seen.contains(id);
  bool partDone(int n) => done.contains(n);

  ChronicleState copyWith({
    int? part,
    int? chapter,
    int? chapterSteps,
    Set<String>? seen,
    Map<String, int>? given,
    Map<String, int>? wins,
    List<int>? done,
    int? pieces,
    bool? ledger,
    bool? ledgerRead,
  }) =>
      ChronicleState(
        part: part ?? this.part,
        chapter: chapter ?? this.chapter,
        chapterSteps: chapterSteps ?? this.chapterSteps,
        seen: seen ?? this.seen,
        given: given ?? this.given,
        wins: wins ?? this.wins,
        done: done ?? this.done,
        pieces: pieces ?? this.pieces,
        ledger: ledger ?? this.ledger,
        ledgerRead: ledgerRead ?? this.ledgerRead,
      );

  Map<String, dynamic> toJson() => {
        'part': part,
        'chapter': chapter,
        'chapterSteps': chapterSteps,
        'seen': [...seen],
        'given': given,
        'wins': wins,
        'done': done,
        'pieces': pieces,
        if (ledger) 'ledger': true,
        if (ledgerRead) 'ledgerRead': true,
      };

  factory ChronicleState.fromJson(Map<String, dynamic> j) {
    Map<String, int> ints(Object? v) => {
          if (v is Map)
            for (final e in v.entries)
              if (e.value is num) '${e.key}': (e.value as num).toInt(),
        };
    return ChronicleState(
      part: ((j['part'] as num?)?.toInt() ?? 0).clamp(0, 3),
      chapter: ((j['chapter'] as num?)?.toInt() ?? 1).clamp(1, 3),
      chapterSteps: (j['chapterSteps'] as num?)?.toInt() ?? 0,
      seen: {for (final x in (j['seen'] as List?) ?? const []) '$x'},
      given: ints(j['given']),
      wins: ints(j['wins']),
      done: [
        for (final x in (j['done'] as List?) ?? const [])
          if (x is num) x.toInt(),
      ],
      pieces: (j['pieces'] as num?)?.toInt() ?? 0,
      ledger: j['ledger'] == true,
      ledgerRead: j['ledgerRead'] == true,
    );
  }
}
