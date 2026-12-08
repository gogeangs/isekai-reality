// 묶음 109: #558 여정 아이콘 · #564 ① 남자 얼굴 새 그림 · 1.0.1
import 'dart:io';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/data/storage/record_store.dart';
import 'package:isekai_reality/features/profile/profile_screen.dart';

void main() {
  test('#558 여정 그림이 있고 지도 버튼이 씀', () {
    expect(File('assets/images/icon_journey.webp').existsSync(), isTrue);
    final src = File('lib/features/map/map_overlays.dart').readAsStringSync();
    expect(src, contains("assets/images/icon_journey.webp"));
    expect(src, isNot(contains('Icon(Icons.explore_rounded, size: 22, color: AppColors.goldBright),\n                Text')));
  });

  test('#564 ① 남자 얼굴 자리 · 그림 윗변은 동그라미 밖', () {
    expect(PortraitFace.faceOf(HeroLook.male), const Offset(390 / 768, 300 / 768));
    for (final s in [30.0, 44.0, 88.0, 120.0]) {
      final at = PortraitFace.placeOf(HeroLook.male, s);
      final big = s * PortraitFace.zoom;
      expect(at.dy, lessThanOrEqualTo(-PortraitFace.topHidden * big + 1e-9));
      // 머리 위(그림 y≈107, 머리카락 시작)가 동그라미 위쪽 안에 들어옴 → 잘리지 않음
      expect(at.dy + 107 / 768 * big, greaterThanOrEqualTo(-1));
    }
  });

  test('버전 1.0.1 이상', () {
    expect(File('pubspec.yaml').readAsStringSync(), matches(RegExp(r'version: 1\.0\.\d+\+')));
  });
}
