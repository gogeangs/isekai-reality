import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Element;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app_controller.dart';
import 'package:isekai_reality/core/rules/rules.dart';
import 'package:isekai_reality/features/legal/consent_screen.dart';
import 'package:isekai_reality/features/legal/legal_screen.dart';
import 'package:isekai_reality/features/mail/mail_screen.dart';
import 'package:isekai_reality/theme/app_colors.dart';
import 'package:isekai_reality/theme/top_notice.dart';

import 'batch52_test.dart' as b52;
import 'batch56_test.dart' as b56;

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
  File('build/screenshots/b106_$name.png')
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

Future<void> _mid(WidgetTester tester, Finder f, [double a = 0.45]) async {
  if (f.evaluate().isEmpty) return;
  await tester.runAsync(() => Scrollable.ensureVisible(tester.element(f), alignment: a));
  await _settle(tester, 2);
}





void main() {
  setUpAll(_loadFonts);
  setUp(() => b56.now = DateTime(2026, 12, 8, 12));
  tearDown(() => b56.now = b52.t0);

  for (final d in _devices) {
    final n = d.$1;

    testWidgets('b106 $n: 약관 바뀜 알림 (배너 · 우편 · 처리방침 새 줄)', (tester) async {
      _device(tester, d);
      late AppController c;
      await tester.runAsync(() async {
        (c, _) = await b56.start(store: b52.account(level: 20), login: false);
        await c.checkLegalNotices();
      });
      expect(c.legalBanner?.notice, LegalRules.v12Notice);
      await _page(
          tester,
          Scaffold(
            backgroundColor: AppColors.deepNight,
            body: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(children: [LegalChangeBanner(controller: c), const Spacer()]),
              ),
            ),
          ));
      expect(find.byKey(const Key('legalBanner')), findsOneWidget);
      await _shot(tester, '${n}_01_약관알림_배너');
      await _done(tester);
      await _page(tester, MailScreen(key: ObjectKey('m$n'), controller: c));
      await tester.tap(find.text('약관이 바뀌어요'));
      await _settle(tester, 4);
      await _shot(tester, '${n}_02_약관알림_우편');
      await _done(tester);
      // 글 파일을 먼저 읽어 두면 화면의 FutureBuilder 가 캐시에서 바로 받음
      await tester.runAsync(() => rootBundle.loadString('assets/legal/privacy.txt'));
      await _page(tester, LegalScreen(doc: LegalDoc.of(LegalKind.privacy)));
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
        await tester.pump();
      }
      expect(find.byKey(const Key('legalVersion')), findsOneWidget);
      final target = find.textContaining('- 대화 · 친구 기록', findRichText: true);
      await tester.scrollUntilVisible(target, 400, scrollable: find.byType(Scrollable).first);
      await _mid(tester, target, 0.35);
      await _shot(tester, '${n}_03_처리방침_보관기간');
      await _done(tester);
    });
  }
}
