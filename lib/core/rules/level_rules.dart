import 'rule_constants.dart';

/// 현재 레벨과 다음 레벨까지의 진행 상황
class LevelProgress {
  const LevelProgress({
    required this.level,
    required this.expIntoLevel,
    required this.expToNext,
  });

  final int level;

  /// 현재 레벨 안에서 모은 경험치 (예: 260)
  final int expIntoLevel;

  /// 이번 레벨에서 다음 레벨까지 필요한 전체 경험치 (예: 375)
  final int expToNext;

  double get ratio => expToNext == 0 ? 0 : expIntoLevel / expToNext;
}

class LevelRules {
  LevelRules._();

  /// Lv.20부터 점점 가파르게 — 지금 값 × (1 + 계수 × (레벨 − 20)) (#486)
  /// 계수 0.04 → 0.06 (#502) → 0.08 (#553) → 0.10 (#553-2)
  static const int steepFrom = 20;
  static const double steepStep = 0.10;

  /// 레벨 표 차례: 96 = 첫 표 (곡선 없음) · 97 = 0.04 · 98 = 0.06 · 99 = 0.08 · 100 = 0.10 ·
  /// 101 = 0.10 + Lv.30부터 × (1 + [lateStep] × (Lv − 30)) (#572, 지금)
  static const int current = 101;

  /// #572 의뢰 보상을 올린 만큼 Lv.30부터 더 가파르게 (7천 보 · 하루 쪽지 하나 기준 Lv.70 274일 이상이 되는 가장 작은 값)
  static const int lateFrom = 30;
  static const double lateStep = 0.016;
  static double stepOf(int curve) => curve >= 100
      ? steepStep
      : curve == 99
          ? 0.08
      : curve == 98
          ? 0.06
          : curve == 97
              ? 0.04
              : 0;

  /// 예전 표에서 옮길 때 그날 기록에 더하는 경험치 (배율 없이 그대로 더함)
  static const String fixKey = 'expFix97';

  /// 0.04 표에서 0.06 표로 옮길 때 더하는 경험치
  static const String fixKey98 = 'expFix98';

  /// [curve] 표에서 그날 더할 옮기기 경험치.
  /// 99 표(#553)부터는 옮기기 경험치를 더하지 않고 새 표로 다시 셈 (출시 전 시험 계정은 레벨이 조금 내려감)
  static int fixOf(Map<String, int> counters, int curve) => curve >= 99
      ? 0
      : (curve >= 97 ? counters[fixKey] ?? 0 : 0) + (curve >= 98 ? counters[fixKey98] ?? 0 : 0);

  static int _curve(bool legacy, int? curve) => legacy ? 96 : curve ?? current;

  /// Lv.[level] 에서 Lv.[level]+1 로 가는 데 필요한 경험치. [legacy]면 첫 표, [curve]면 그 차례 표
  static int expRequiredFor(int level, {bool legacy = false, int? curve}) {
    assert(level >= 1);
    final base = RuleConstants.levelBaseExp + RuleConstants.levelStepExp * (level - 1);
    final c = _curve(legacy, curve);
    final step = stepOf(c);
    if (step == 0 || level <= steepFrom) return base;
    final late = c >= 101 && level > lateFrom ? 1 + lateStep * (level - lateFrom) : 1.0;
    return (base * (1 + step * (level - steepFrom)) * late).round();
  }

  /// Lv.1 에서 Lv.[level] 에 도달하기까지 필요한 누적 경험치
  static int totalExpToReach(int level, {bool legacy = false, int? curve}) {
    var total = 0;
    for (var l = 1; l < level; l++) {
      total += expRequiredFor(l, legacy: legacy, curve: curve);
    }
    return total;
  }

  /// 누적 경험치로 레벨과 진행 상황을 계산한다
  static LevelProgress fromTotalExp(int totalExp, {bool legacy = false, int? curve}) {
    var level = 1;
    var remaining = totalExp < 0 ? 0 : totalExp;
    while (remaining >= expRequiredFor(level, legacy: legacy, curve: curve)) {
      remaining -= expRequiredFor(level, legacy: legacy, curve: curve);
      level++;
    }
    return LevelProgress(
      level: level,
      expIntoLevel: remaining,
      expToNext: expRequiredFor(level, legacy: legacy, curve: curve),
    );
  }

  /// 예전 표의 레벨 · 진행 비율을 지키는 [curve] 표의 누적 경험치
  static int carryOver(LevelProgress old, {int? curve}) =>
      totalExpToReach(old.level, curve: curve) + (old.ratio * expRequiredFor(old.level, curve: curve)).floor();
}
