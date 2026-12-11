import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Element;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app_controller.dart';
import 'package:isekai_reality/core/models/armory.dart';
import 'package:isekai_reality/core/rules/rules.dart';
import 'package:isekai_reality/data/storage/record_store.dart';
import 'package:isekai_reality/features/act3/ally_screens.dart';
import 'package:isekai_reality/features/smithy/smithy_screen.dart';
import 'package:isekai_reality/theme/top_notice.dart';

import 'batch52_test.dart' as b52;
import 'batch56_test.dart' as b56;
import 'batch96_test.dart' as t96;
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
  File('build/screenshots/b96_$name.png')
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





/// 3막 필드 [n]번 싸운 뒤: 나는 갑옷 · 단검 · 모자, 동료(첫째)는 갑옷 · 모자
Future<AppController> afterFields(int n) async {
  final c0 = await t95.act3With(choice: 'garen');
  final store = c0.store as InMemoryRecordStore;
  await store.saveJson(
      'armory',
      Armory(
        items: const [
          EquipItem(uid: 'm1', base: EquipBase.armor, grade: EquipGrade.blue),
          EquipItem(uid: 'm2', base: EquipBase.dagger, grade: EquipGrade.purple, enhance: 2),
          EquipItem(uid: 'm3', base: EquipBase.cap, grade: EquipGrade.green),
          EquipItem(uid: 'a1', base: EquipBase.armor, grade: EquipGrade.blue),
          EquipItem(uid: 'a2', base: EquipBase.cap, grade: EquipGrade.white),
        ],
        equipped: const {EquipSlot.body: 'm1', EquipSlot.weapon: 'm2', EquipSlot.head: 'm3'},
        nextId: 10,
      ).toJson());
  final c = (await b52.start(store)).$1;
  for (final u in ['a1', 'a2']) {
    await c.equipAlly(c.partyAllies.first.id, u);
  }
  for (var i = 0; i < n; i++) {
    await t96.field(c);
    await c.store.saveJson('act3', c.act3.copyWith(energy: 100).toJson());
  }
  return (await b52.start(store)).$1;
}

void main() {
  setUpAll(_loadFonts);
  setUp(() => b56.now = b52.t0);

  for (final d in _devices) {
    final n = d.$1;

    testWidgets('b96 $n: 3막 장비 닳기', (tester) async {
      _device(tester, d);
      late AppController c;
      await tester.runAsync(() async => c = await afterFields(9));
      await _page(tester, SmithyFnScreen(key: UniqueKey(), controller: c, fn: SmithyFn.repair));
      await _settle(tester, 4);
      await _shot(tester, '${n}_01_대장간수리_내장비');
      await tester.scrollUntilVisible(_allyGroup(), 300, scrollable: find.byType(Scrollable).last);
      await tester.runAsync(() => Scrollable.ensureVisible(tester.element(_allyGroup()), alignment: 0.1));
      await _settle(tester, 3);
      await _shot(tester, '${n}_02_대장간수리_동료장비');
      await _done(tester);
      await _page(tester, AllyDetailScreen(key: UniqueKey(), controller: c, allyId: c.partyAllies.first.id));
      await tester.scrollUntilVisible(find.byKey(const Key('allySlot_body')), 300, scrollable: find.byType(Scrollable).first);
      await _mid(tester, find.byKey(const Key('allySlot_body')));
      await _shot(tester, '${n}_03_동료상세_내구도_필드9번뒤');
      await _done(tester);
    });
  }
}

Finder _allyGroup() => find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key as ValueKey<String>).value.startsWith('group_ally_')).first;
