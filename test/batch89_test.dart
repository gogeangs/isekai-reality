import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/core/rules/rules.dart';

/// 묶음 89: 3막 등불 보스 재료 그림 · 모든 재료에 그림 파일
void main() {
  test('#444 재료는 모두 그림 파일이 있음 (보스 재료 5종 포함)', () {
    for (final m in Materials.all) {
      expect(File(m.asset).existsSync(), isTrue, reason: m.name);
    }
    for (final id in [MaterialId.hollowPlate, MaterialId.cartWheel, MaterialId.elderBark, MaterialId.captainCrest, MaterialId.undyingEmber]) {
      expect(Materials.info(id).asset, 'assets/images/mat_${id.name}.webp');
    }
  });
}
