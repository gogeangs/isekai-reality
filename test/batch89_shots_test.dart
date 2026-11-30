// 묶음 89 (build/screenshots/b89_*) — 큰 iPhone · SE

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Element;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app_controller.dart';
import 'package:isekai_reality/core/rules/rules.dart';
import 'package:isekai_reality/theme/top_notice.dart';

import 'batch52_test.dart' as b52;
import 'batch53_test.dart' as b53;
import 'batch57_regions_test.dart' as r57;
import 'batch85_test.dart' show awakened;
import 'package:isekai_reality/data/storage/record_store.dart';
import 'package:isekai_reality/features/act3/act3_town.dart';
import 'package:isekai_reality/features/smithy/boss_gear_tab.dart';
import 'package:isekai_reality/features/town/bag_tab.dart';
import 'package:isekai_reality/core/models/daily_record.dart';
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
  File('build/screenshots/b89_$name.png')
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
  await tester.pump(const Duration(seconds: 3));
}


Future<void> _mid(WidgetTester tester, Finder f) async {
  await tester.runAsync(() => Scrollable.ensureVisible(tester.element(f), alignment: 0.45));
  await _settle(tester, 2);
}


const _bossMats = {'hollowPlate': 6, 'cartWheel': 6, 'elderBark': 6, 'captainCrest': 6, 'undyingEmber': 6};

void main() {
  setUpAll(_loadFonts);
  setUp(() => b56.now = b52.t0);

  for (final d in _devices) {
    final n = d.$1;

    testWidgets('b89 $n: 1 피피의 노점 몇 개', (tester) async {
      _device(tester, d);
      late AppController c;
      await tester.runAsync(() async {
        final c0 = await b53.opened();
        await c0.store.saveJson('jobs', awakened()['jobs'] as Map<String, dynamic>);
        c = (await b52.start(c0.store as InMemoryRecordStore)).$1;
      });
      final item = c.stallItems.first;
      Future<void> sheet(String name) async {
        await _page(tester, TownScreen(key: UniqueKey(), controller: c));
        await tester.scrollUntilVisible(find.byKey(Key('stall_${item.name}')), 300, scrollable: find.byType(Scrollable).first);
        await _mid(tester, find.byKey(Key('stall_${item.name}')));
        await _shot(tester, '${n}_${name}_노점');
        await tester.tap(find.byKey(Key('stall_${item.name}')));
        await _settle(tester, 4);
        if (find.byKey(const Key('buyPlus')).evaluate().isNotEmpty) {
          await tester.tap(find.byKey(const Key('buyPlus')));
          await _settle(tester, 2);
        }
        await _shot(tester, '${n}_${name}_몇개창');
        await tester.tap(find.byKey(const Key('buyCancel')));
        await _settle(tester, 3);
      }

      await sheet('01_흥정전');
      await tester.runAsync(() async {
        await c.buyBook(JobSkill.bookHaggle);
        await c.raiseSkill(JobSkill.bookHaggle);
        await c.raiseSkill(JobSkill.bookHaggle);
      });
      await sheet('02_흥정Lv3');
      await _done(tester);
    });

    testWidgets('b89 $n: 2 보스 재료 그림', (tester) async {
      _device(tester, d);
      late AppController c;
      await tester.runAsync(() async {
        final c0 = await r57.inRegion(RegionRules.all.last, more: {'aurel:lamp'});
        await c0.store.upsert(DailyRecord(date: DateTime(2026, 11, 2), gains: _bossMats));
        c = (await b52.start(c0.store as InMemoryRecordStore)).$1;
      });
      await _page(tester, Scaffold(body: BagTab(key: UniqueKey(), controller: c)));
      await _shot(tester, '${n}_03_가방_보스재료');
      await _page(tester, Scaffold(body: SafeArea(child: ListView(padding: const EdgeInsets.all(12), children: [BossGearTab(key: UniqueKey(), controller: c)]))));
      final f = find.byKey(const Key('regionWeapon'));
      if (f.evaluate().isEmpty) {
        await tester.scrollUntilVisible(f, 300, scrollable: find.byType(Scrollable).first);
      }
      await _mid(tester, f);
      await _shot(tester, '${n}_04_대장간_지역무기_재료1');
      for (final r in RegionRules.all) {
        final g = find.byKey(Key('regionWeapon_${r.prefix}'));
        await tester.scrollUntilVisible(g, 300, scrollable: find.byType(Scrollable).first);
      }
      await _mid(tester, find.byKey(Key('regionWeapon_${RegionRules.all[2].prefix}')));
      await _shot(tester, '${n}_05_대장간_지역무기_재료2');
      await _mid(tester, find.byKey(Key('regionWeapon_${RegionRules.all.last.prefix}')));
      await _shot(tester, '${n}_06_대장간_지역무기_재료3');
      await _done(tester);
    });
  }
}
