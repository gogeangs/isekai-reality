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

  /// 묶음 97 #486: Lv.20부터 점점 가파르게 — 지금 값 × (1 + 0.04 × (레벨 − 20))
  static const int steepFrom = 20;
  static const double steepStep = 0.04;

  /// 묶음 97 #486: 예전 표에서 옮길 때 그날 기록에 더하는 경험치 (배율 없이 그대로 더함)
  static const String fixKey = 'expFix97';

  /// Lv.[level] 에서 Lv.[level]+1 로 가는 데 필요한 경험치. [legacy]면 묶음 96까지의 표
  static int expRequiredFor(int level, {bool legacy = false}) {
    assert(level >= 1);
    final base = RuleConstants.levelBaseExp + RuleConstants.levelStepExp * (level - 1);
    if (legacy || level <= steepFrom) return base;
    return (base * (1 + steepStep * (level - steepFrom))).round();
  }

  /// Lv.1 에서 Lv.[level] 에 도달하기까지 필요한 누적 경험치
  static int totalExpToReach(int level, {bool legacy = false}) {
    var total = 0;
    for (var l = 1; l < level; l++) {
      total += expRequiredFor(l, legacy: legacy);
    }
    return total;
  }

  /// 누적 경험치로 레벨과 진행 상황을 계산한다
  static LevelProgress fromTotalExp(int totalExp, {bool legacy = false}) {
    var level = 1;
    var remaining = totalExp < 0 ? 0 : totalExp;
    while (remaining >= expRequiredFor(level, legacy: legacy)) {
      remaining -= expRequiredFor(level, legacy: legacy);
      level++;
    }
    return LevelProgress(
      level: level,
      expIntoLevel: remaining,
      expToNext: expRequiredFor(level, legacy: legacy),
    );
  }

  /// 묶음 97 #486: 예전 표의 레벨 · 진행 비율을 지키는 새 표의 누적 경험치
  static int carryOver(LevelProgress old) =>
      totalExpToReach(old.level) + (old.ratio * expRequiredFor(old.level)).floor();
}
