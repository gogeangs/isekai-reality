import 'dart:math' as math;

import '../models/daily_record.dart';
import 'rule_constants.dart';

/// 일일 퀘스트 하나의 진행 상태
class QuestProgress {
  const QuestProgress({
    required this.title,
    required this.current,
    required this.target,
    required this.unit,
  });

  final String title;
  final int current;
  final int target;

  /// 화면에 붙일 단위 (예: '보', '분')
  final String unit;

  bool get completed => current >= target;
  double get ratio => target == 0 ? 1 : (current / target).clamp(0, 1).toDouble();
}

/// 일일 퀘스트 3개: 걸음 · 던전 · 필드 몬스터
/// (11-10 수면·공부 대신, 같은 날 안개를 없애며 '새 안개 걷기'를 '던전 1번 열기'로)
class QuestRules {
  QuestRules._();

  /// 상인 「발 넓은 상인」이 붙인 네 번째 의뢰 (그날 기록에 1)
  static const String quest4Key = 'quest4';

  /// 그날 잡화상에서 사고판 횟수
  static const String shopTradeKey = 'shopTrade';

  /// 그날 의뢰 수 (보통 3, 상인이면 4)
  static int perDay(DailyRecord r) =>
      RuleConstants.questsPerDay + ((r.counters[quest4Key] ?? 0) > 0 ? 1 : 0);

  static List<QuestProgress> forDay(DailyRecord record) {
    // #572-2 던전 · 사냥 목표는 받은 날 레벨 따라 (걸음 · 거래는 그대로)
    final lv = questLvOf(record);
    final dungeon = hardOf(1, lv);
    final hunt = hardOf(1, lv);
    return [
        QuestProgress(
          title: '${_comma(record.stepGoal)}보 걷기',
          current: record.steps,
          target: record.stepGoal,
          unit: '보',
        ),
        QuestProgress(
          title: '던전 $dungeon번 열기',
          current: record.dungeonRuns.length,
          target: dungeon,
          unit: '번',
        ),
        QuestProgress(
          title: '필드 몬스터 $hunt마리 사냥',
          current: record.fieldMonstersPurified,
          target: hunt,
          unit: '마리',
        ),
        if ((record.counters[quest4Key] ?? 0) > 0)
          QuestProgress(
            title: '잡화상 거래 1번',
            current: record.counters[shopTradeKey] ?? 0,
            target: 1,
            unit: '번',
          ),
      ];
  }

  static int completedCount(DailyRecord record) =>
      forDay(record).where((q) => q.completed).length;

  /// 퀘스트 하나를 마치면 받는 경험치
  static int get rewardExp => RuleConstants.questExp;

  /// 3개를 모두 마치면 더 받는 경험치
  static int get allDoneBonusExp => RuleConstants.questAllBonusExp;

  // ───────────── #552 레벨 따라 조금씩 (Lv.10까지 그대로)

  /// 경험치 배수: 1 + 0.06 × (Lv − 10) (#572, 예전 0.04)
  static double expMult(int lv) => lv <= 10 ? 1 : 1 + 0.06 * (lv - 10);

  /// 금화 배수: 1 + 0.04 × (Lv − 10) (#572, 예전 0.02)
  static double goldMult(int lv) => lv <= 10 ? 1 : 1 + 0.04 * (lv - 10);

  /// #572 의뢰 난도: 사냥 · 채집 · 던전 목표 수 × (1 + 0.02 × (Lv − 10)), 최대 ×2 (Lv.60)
  static double hardMult(int lv) => lv <= 10 ? 1 : (1 + 0.02 * (lv - 10)).clamp(1.0, 2.0);

  /// 레벨 따라 목표 수가 늘어나는 의뢰 (사냥 · 채집 · 던전 · #572-2 만들기 · 원정). 걸음 · 거래 · 3막은 그대로
  static bool hardCounter(String counter) =>
      counter.startsWith('hunt:') ||
      counter == 'huntAll' ||
      counter == 'harvest' ||
      counter == 'dungeonClear' ||
      counter == 'brew' ||
      counter == 'expedition' ||
      counter == smithyProcKey ||
      counter == workshopProcKey;
  static int hardTarget(String counter, int target, int lv) => hardCounter(counter)
      ? hardOf(target, lv)
      // #583 수식어 붙은 몬스터는 드물어서 Lv.50부터 한 마리만 더 (그 위로는 그대로)
      : counter == 'modded' && lv >= moddedStepLevel
          ? target + 1
          : target;

  /// #583 「수식어 붙은 몬스터 사냥」이 한 마리 늘어나는 레벨
  static const int moddedStepLevel = 50;

  /// #584 가공 의뢰 셈: 다 된 가공을 꺼낸 때 한 번 (바로 완료로 받은 것도)
  static const smithyProcKey = 'smithyProc'; // 대장간 재료 가공
  static const workshopProcKey = 'workshopProc'; // 공방 재료 가공 · 재료 올리기 · 교환 · 정제

  /// 목표 수 × 난도 배수 (반올림, 0보다 작아지지 않게)
  static int hardOf(int target, int lv) =>
      target <= 0 ? target : math.max(1, (target * hardMult(lv)).round());

  /// #572-2 일일 의뢰를 받은 때(그날 첫 저장)의 레벨. 지난 기록 · 이미 의뢰를 마친 날엔 1 (목표 그대로)
  static const questLvKey = 'questLv';
  static int questLvOf(DailyRecord r) => r.counters[questLvKey] ?? 1;
  static int expAt(int base, int lv) => (base * expMult(lv)).round();
  static int goldAt(int base, int lv) => (base * goldMult(lv)).round();

  /// #572 그날 새로 마친 일일 · 주간 의뢰 수 (단계 재료를 줄 몫) · 준 몫
  static const matDueKey = 'questMatDue';
  static const matPaidKey = 'questMatPaid';

  /// 그날 의뢰 보상을 받은 때의 레벨 (지난 기록엔 없음 → 배수 1)
  static const boardLvKey = 'boardLv';
  static int boardLvOf(DailyRecord r) => r.counters[boardLvKey] ?? 1;

  static int rewardExpAt(int lv) => expAt(rewardExp, lv);
  static int allDoneBonusExpAt(int lv) => expAt(allDoneBonusExp, lv);

  static bool allDone(DailyRecord r) => r.questsCompleted >= perDay(r);

  /// 3개를 모두 마친 날이 며칠째 이어지는지 (보상 없이 표시만, 11-10 결정).
  /// 오늘을 아직 다 못 했으면 어제까지 이어진 일수.
  static int allDoneStreak(List<DailyRecord> history) {
    if (history.isEmpty) return 0;
    var i = history.length - 1;
    if (!allDone(history[i])) i--;
    var n = 0;
    DateTime? prev;
    for (; i >= 0; i--) {
      final r = history[i];
      if (!allDone(r)) break;
      final d = DateTime(r.date.year, r.date.month, r.date.day);
      if (prev != null && prev.difference(d).inDays != 1) break;
      prev = d;
      n++;
    }
    return n;
  }

  static String _comma(int n) => n.toString().replaceAllMapped(
      RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},');
}
