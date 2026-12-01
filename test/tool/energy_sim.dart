// 개발용: 묶음 90 #447 여정 기력 100으로 오르는 레벨 (flutter test test/tool/energy_sim.dart)
import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/core/rules/rules.dart';

double run(int lv0, int cost, {int foes = 1}) {
  var exp = LevelRules.totalExpToReach(lv0).toDouble();
  var lv = lv0;
  for (var e = 100; e >= cost; e -= cost) {
    exp += (Act3Rules.fieldExp * foes * WalkRewardRules.huntMult(lv)).round();
    while (exp >= LevelRules.totalExpToReach(lv + 1)) {
      lv++;
    }
  }
  final into = (exp - LevelRules.totalExpToReach(lv)) / (LevelRules.totalExpToReach(lv + 1) - LevelRules.totalExpToReach(lv));
  return lv + into - lv0;
}

void main() {
  test('energy', () {
    for (final lv in [25, 31, 35]) {
      print('Lv.$lv | 한 마리: 전 ${run(lv, 5).toStringAsFixed(2)} · 뒤 ${run(lv, 10).toStringAsFixed(2)} | 두 마리: 전 ${run(lv, 5, foes: 2).toStringAsFixed(2)} · 뒤 ${run(lv, 10, foes: 2).toStringAsFixed(2)}');
    }
  });
}
