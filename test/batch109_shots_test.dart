// 묶음 109 화면: #558 지도 여정 아이콘 · #564 ① 남자 얼굴 새 그림
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Element;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app_controller.dart';
import 'package:isekai_reality/data/storage/record_store.dart';
import 'package:isekai_reality/features/map/map_screen.dart';
import 'package:isekai_reality/features/profile/profile_screen.dart';
import 'package:isekai_reality/theme/app_colors.dart';
import 'package:isekai_reality/theme/ornaments.dart';
import 'package:isekai_reality/theme/top_notice.dart';

import 'batch52_test.dart' as b52;
import 'batch56_test.dart' as b56;
import 'batch95_test.dart' as t95;

final _root = GlobalKey();

Future<void> _loadFonts() async {
  for (final family in ['Roboto', 'FlutterTest']) {
    final korean = FontLoader(family);
    for (final f in ['NanumGothic-Regular', 'NanumGothic-Bold', 'NanumGothic-ExtraBold']) {
      korean.addFont(File('test/fonts/$f.ttf').readAsBytes().then((b) => ByteData.view(b.buffer)));
    }
    await korean.load();
  }
  final manifest = jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
  for (final family in manifest.cast<Map<String, dynamic>>()) {
    final loader = FontLoader(family['family'] as String);
    for (final font in (family['fonts'] as List).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
}

Future<void> _shot(WidgetTester tester, String name) async {
  await tester.runAsync(() async {
    for (final element in find.byType(Image).evaluate()) {
      final image = element.widget as Image;
      await precacheImage(image.image, element, onError: (_, __) {});
    }
  });
  await tester.pump();
  for (var i = 0; i < 2; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump();
  }
  final boundary = tester.renderObject(find.byKey(_root)) as RenderRepaintBoundary;
  final bytes = await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1.5);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  });
  File('build/screenshots/b109_$name.png')
    ..createSync(recursive: true)
    ..writeAsBytesSync(bytes!);
}

const _devices = [
  ('SE', Size(750, 1334), 2.0, 40.0, 0.0),
  ('큰iPhone', Size(1290, 2796), 3.0, 177.0, 102.0),
];

void _device(WidgetTester tester, (String, Size, double, double, double) d) {
  tester.view.physicalSize = d.$2;
  tester.view.devicePixelRatio = d.$3;
  tester.view.padding = FakeViewPadding(top: d.$4, bottom: d.$5);
  tester.view.viewPadding = FakeViewPadding(top: d.$4, bottom: d.$5);
  addTearDown(tester.view.reset);
}

Future<void> _settle(WidgetTester tester, [int n = 6]) async {
  for (var i = 0; i < n; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

Future<void> _page(WidgetTester tester, Widget home) async {
  await tester.pumpWidget(RepaintBoundary(
    key: _root,
    child: MaterialApp(
        key: UniqueKey(),
        debugShowCheckedModeBanner: false,
        theme: ThemeData(brightness: Brightness.dark, fontFamily: 'Roboto'),
        builder: (context, child) => TopNoticeHost(child: child!),
        home: home),
  ));
  await _settle(tester);
}


Future<void> _done(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 9));
}








void main() {
  setUpAll(_loadFonts);
  setUp(() => b56.now = b52.t0);

  for (final d in _devices) {
    final n = d.$1;

    testWidgets('b109 $n: 지도 여정 · 남 · 여 얼굴', (tester) async {
      _device(tester, d);
      late AppController c;
      await tester.runAsync(() async => c = await t95.act3With());
      await _page(tester, Scaffold(body: MapScreen(key: UniqueKey(), controller: c)));
      await _settle(tester, 4);
      expect(find.byKey(const Key('mapJourneyIcon')), findsOneWidget);
      await _shot(tester, '${n}_01_지도_여정버튼');
      await _done(tester);
      for (final look in HeroLook.values) {
        await tester.runAsync(() async {
          final s = c.store as InMemoryRecordStore;
          await s.saveProfile(c.profile.copyWith(look: look));
          c = (await b52.start(s)).$1;
        });
        await _page(tester, ProfileScreen(key: UniqueKey(), controller: c));
        await _settle(tester, 4);
        await _shot(tester, '${n}_02_프로필_${look == HeroLook.male ? '남' : '여'}');
        await _done(tester);
      }
      await _page(
          tester,
          Scaffold(
              body: NightBackground(
                  child: SafeArea(
                      child: Padding(
            padding: const EdgeInsets.all(16),
            child: Wrap(spacing: 16, runSpacing: 16, children: [
              for (final look in HeroLook.values)
                for (final s in [120.0, 88.0, 44.0, 30.0])
                  Container(
                    width: s,
                    height: s,
                    decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFF1A1D4A),
                        border: Border.all(color: AppColors.goldBright, width: 2)),
                    clipBehavior: Clip.antiAlias,
                    child: PortraitFace(look: look),
                  ),
            ]),
          )))));
      await _settle(tester, 2);
      await _shot(tester, '${n}_03_얼굴_크기별');
      await _done(tester);
    });
  }
}
