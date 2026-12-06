// #538: 권한 설명을 뺄 때 그 권한을 쓰는 패키지가 남아 있으면 실패하는 시험.
// 애플은 패키지가 들어 있기만 해도 설명을 요구하고, 없으면 업로드 뒤 처리에서 빌드를 뺀다 (ITMS-90683).

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 패키지 → 꼭 있어야 하는 iOS 설명 (tool/prepare_ios.py) · Android 권한 (tool/prepare_android.py)
const _needs = <String, ({List<String> ios, List<String> android})>{
  'image_picker': (
    ios: [
      'NSPhotoLibraryUsageDescription',
      'NSCameraUsageDescription',
      'NSMicrophoneUsageDescription',
      'NSPhotoLibraryAddUsageDescription',
    ],
    android: [],
  ),
  'camera': (ios: ['NSCameraUsageDescription', 'NSMicrophoneUsageDescription'], android: ['android.permission.CAMERA']),
  'gal': (ios: ['NSPhotoLibraryAddUsageDescription', 'NSPhotoLibraryUsageDescription'], android: []),
  'geolocator': (ios: ['NSLocationWhenInUseUsageDescription'], android: ['android.permission.ACCESS_FINE_LOCATION']),
  'health': (
    ios: ['NSHealthShareUsageDescription', 'NSHealthUpdateUsageDescription'],
    android: ['android.permission.health.READ_STEPS'],
  ),
  'app_tracking_transparency': (ios: ['NSUserTrackingUsageDescription'], android: []),
  'google_mobile_ads': (ios: ['GADApplicationIdentifier'], android: []),
  'flutter_local_notifications': (ios: [], android: ['android.permission.POST_NOTIFICATIONS']),
};

void main() {
  final pubspec = File('pubspec.yaml').readAsStringSync();
  final ios = File('tool/prepare_ios.py').readAsStringSync();
  final android = File('tool/prepare_android.py').readAsStringSync();
  bool uses(String p) => RegExp('^  $p:', multiLine: true).hasMatch(pubspec);

  test('들어 있는 패키지가 요구하는 권한 설명이 모두 있음', () {
    expect(uses('image_picker'), isTrue, reason: '문의 사진 첨부');
    for (final e in _needs.entries) {
      if (!uses(e.key)) continue;
      for (final k in e.value.ios) {
        expect(ios, contains('"$k"'), reason: '${e.key} → iOS $k (없으면 TestFlight 처리에서 빌드가 빠짐)');
      }
      for (final k in e.value.android) {
        expect(android, contains(k), reason: '${e.key} → Android $k');
      }
    }
  });

  test('사진 · 카메라 설명은 문의 사진 첨부 문구', () {
    expect(ios, contains('문의에 사진을 붙일 때만 앨범에서 골라요.'));
    expect(ios, contains('문의에 붙일 사진을 찍을 때만 써요.'));
    expect(ios, contains('앨범에 사진을 저장하지 않아요.'));
    expect(File('assets/legal/privacy.txt').readAsStringSync(), contains('화면 사진(보낸 경우)'));
  });
}
