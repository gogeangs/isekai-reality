// 묶음 110 화면: #565 가마솥 펫 간식 → 펫에게 주기
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Element;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app_controller.dart';
import 'package:isekai_reality/features/pets/pet_screen.dart';
import 'package:isekai_reality/features/town/bag_tab.dart';
import 'package:isekai_reality/theme/ornaments.dart';
import 'package:isekai_reality/theme/top_notice.dart';

import 'batch52_test.dart' as b52;
import 'batch53_test.dart' as b53;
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
  File('build/screenshots/b110_$name.png')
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






Future<void> _tapIf(WidgetTester tester, Finder f, [int settle = 4]) async {
  if (f.evaluate().isEmpty) return;
  await tester.tap(f.first, warnIfMissed: false);
  await _settle(tester, settle);
}




Widget _opener(void Function(BuildContext) open) => Scaffold(
    body: NightBackground(
        child: Builder(
            builder: (ctx) => Center(
                child: TextButton(key: const Key('open'), onPressed: () => open(ctx), child: const Text(''))))));

Future<void> _openTap(WidgetTester tester, Widget opener) async {
  await _page(tester, opener);
  await tester.tap(find.byKey(const Key('open')));
  await _settle(tester, 5);
}

void main() {
  setUpAll(_loadFonts);
  setUp(() => b56.now = b52.t0);

  for (final d in _devices) {
    final n = d.$1;

    testWidgets('b110 $n: 가마솥 펫 간식 주기', (tester) async {
      _device(tester, d);
      late AppController c;
      await tester.runAsync(() async {
        c = await b53.opened();
        await c.admitBagForTest({'item:bulssiPotion': 1, 'alc:spiritPotion': 1, 'alc:spiritPotion*': 2, 'alc:spiritPotion**': 1});
      });
      final uid = c.pets.pets.first.uid;
      // 가방 상세: 「펫에게 주기」
      await _openTap(tester, _opener((ctx) => showBagEntry(ctx, c, const PotionEntry('spiritPotion*', 2))));
      await _shot(tester, '${n}_01_가방_펫간식좋음_펫에게주기');
      await _tapIf(tester, find.byKey(const Key('giveSnackToPet')));
      await _shot(tester, '${n}_02_펫고르기');
      await _tapIf(tester, find.byKey(Key('snackPet_$uid')));
      await _shot(tester, '${n}_03_준뒤_알림');
      await _done(tester);
      // 펫 화면 먹이 주기 창: 상점 + 가마솥 합쳐 셈
      await _page(tester, PetScreen(key: UniqueKey(), controller: c));
      await _settle(tester, 4);
      await _mid(tester, find.byKey(Key('petFeed_$uid')), 0.8);
      await _tapIf(tester, find.byKey(Key('petFeed_$uid')));
      await _shot(tester, '${n}_04_먹이주기_펫간식_합쳐셈');
      await _done(tester);
    });
  }
}
