import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Element;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app_controller.dart';
import 'package:isekai_reality/core/rules/rules.dart';
import 'package:isekai_reality/core/models/chronicle_state.dart';
import 'package:isekai_reality/data/storage/record_store.dart';
import 'package:isekai_reality/features/act3/act3_town.dart';
import 'package:isekai_reality/features/act4/act4_screens.dart';
import 'package:isekai_reality/features/act5/erbard_screens.dart';
import 'package:isekai_reality/features/jobs/job_picker.dart';
import 'package:isekai_reality/features/map/map_screen.dart';
import 'package:isekai_reality/features/profile/title_celebration.dart';
import 'package:isekai_reality/features/settings/settings_screen.dart';
import 'package:isekai_reality/features/smithy/smithy_screen.dart';
import 'package:isekai_reality/features/town/bag_tab.dart';
import 'package:isekai_reality/theme/ornaments.dart';
import 'package:isekai_reality/theme/top_notice.dart';

import 'batch102_test.dart' as t102;
import 'batch52_test.dart' as b52;
import 'batch53_test.dart' as b53;
import 'batch56_test.dart' as b56;
import 'batch85_test.dart' show awakened;
import 'support/village_seed.dart';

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
  File('build/screenshots/b102_$name.png')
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



Future<void> _scene(WidgetTester tester, AppController c, Act4Scene s, String name) async {
  await _page(tester, Act4SceneScreen(key: UniqueKey(), controller: c, scene: s, act: 6));
  await _settle(tester, 8);
  await _shot(tester, name);
  await _done(tester);
}

void main() {
  setUpAll(_loadFonts);
  setUp(() => b56.now = b52.t0);

  for (final d in _devices) {
    final n = d.$1;

    testWidgets('b102 $n: 연대기 장면 · 할 일 · 칭호 · 장부', (tester) async {
      _device(tester, d);
      late AppController c;
      await tester.runAsync(() async => c = await t102.chronAccount());
      // 1편 1장 여는 장면 (오델)
      await _scene(tester, c, ChronicleRules.c11.opening, '${n}_01_연대기1편_1장_오델');
      await tester.runAsync(() async {
        await t102.seeChron(c);
        await c.admitBagForTest({'hardWood': 3, 'herbExtract': 1});
        await c.chronGive(ChronicleRules.c11.gives.first);
      });
      await _page(tester, Scaffold(body: SafeArea(child: SingleChildScrollView(child: ChronicleSheet(controller: c)))));
      await _shot(tester, '${n}_02_연대기_할일_걷기부탁');
      await _done(tester);
      await _page(tester, ErbardScreen(key: UniqueKey(), controller: c));
      await _settle(tester, 6);
      await _mid(tester, find.byKey(const Key('chronStory')), 0.5);
      await _shot(tester, '${n}_03_에르바르드_연대기줄');
      await _done(tester);
      // 세 장면 그림
      await _scene(tester, c, ChronicleRules.c13.ending!, '${n}_04_장면_종루의종');
      await _scene(tester, c, ChronicleRules.c23.opening, '${n}_05_장면_흑등의장부');
      await _scene(tester, c, ChronicleRules.c33.opening, '${n}_06_장면_잿불화로');
      // 세 칭호
      for (final (i, t) in [(7, TitleId.chronBell), (8, TitleId.chronLedger), (9, TitleId.chronForge)]) {
        await _page(tester, Scaffold(backgroundColor: const Color(0xFF05060F),
            body: TitleCelebration(key: UniqueKey(), controller: c, title: t, start: 1.0)));
        await _shot(tester, '${n}_0${i}_칭호_${TitleRules.info(t).name}');
        await _done(tester);
      }
      // 2편 · 장부 조각 (닫힌 3편 → 업데이트 때)
      late AppController p2;
      await tester.runAsync(() async {
        p2 = await t102.chronAccount(chron: const ChronicleState(part: 1, chapter: 3, done: [1]), open: {1, 2});
        await t102.seeChron(p2);
        p2 = await t102.walked(p2);
        await t102.winAll(p2, ChronicleRules.c21.fights.single);
        await t102.seeChron(p2);
      });
      await _page(tester, Scaffold(body: SafeArea(child: SingleChildScrollView(child: ChronicleSheet(controller: p2)))));
      await _shot(tester, '${n}_10_연대기2편_요새_장부조각');
      await _done(tester);
      late AppController led;
      await tester.runAsync(() async =>
          led = await t102.chronAccount(chron: const ChronicleState(part: 2, chapter: 3, done: [1, 2], ledger: true), open: {1, 2}));
      await _page(tester, Scaffold(body: SafeArea(child: SingleChildScrollView(child: ChronicleSheet(controller: led)))));
      await _shot(tester, '${n}_11_연대기_다음이야기는업데이트때');
      await _done(tester);
      await _page(tester, Scaffold(body: BagTab(key: UniqueKey(), controller: led)));
      await _tapIf(tester, find.byKey(const Key('bagTab_other')));
      final book = find.byWidgetPredicate(
          (w) => w is Image && w.image is AssetImage && (w.image as AssetImage).assetName == ChronicleRules.ledgerImage);
      await _tapIf(tester, book);
      await _shot(tester, '${n}_12_가방_흑등의장부');
      expect(find.byKey(const Key('discardAll')), findsNothing, reason: '이야기 물건은 버리지 않음');
      await _tapIf(tester, find.byKey(const Key('ledgerRead')), 8);
      await _shot(tester, '${n}_13_장부읽기');
      await _done(tester);
    });

    testWidgets('b102 $n: 소리 설정 · 화로 · 노점 · 직업 · 지도', (tester) async {
      _device(tester, d);
      late AppController c;
      await tester.runAsync(() async => c = await startVillage(30,
          clock: () => b52.t0, gains: {'ironShard': 12, 'gold': 5000}));
      await _page(tester, Scaffold(body: SettingsScreen(key: UniqueKey(), controller: c)));
      await tester.scrollUntilVisible(find.byKey(const Key('feelBgm')), 200, scrollable: find.byType(Scrollable).first);
      await _mid(tester, find.byKey(const Key('feelBgm')));
      await _shot(tester, '${n}_14_설정_배경음악_효과음');
      await _done(tester);
      // 대장간 화로
      await _page(tester, SmithyScreen(key: UniqueKey(), controller: c));
      await tester.tap(find.byKey(const Key('smithyTab_4')));
      await _settle(tester, 4);
      await _shot(tester, '${n}_15_대장간_화로_쉼');
      final go = find.descendant(of: find.byKey(const Key('processRow_ingot')), matching: find.byType(GoldButton));
      await _mid(tester, go, 0.75);
      await tester.tap(go);
      var flew = false;
      for (var i = 0; i < 40 && !flew; i++) {
        await tester.pump(const Duration(milliseconds: 40));
        if (find.byKey(const Key('benchFlight')).evaluate().isNotEmpty) {
          await tester.pump(const Duration(milliseconds: 200));
          await tester.runAsync(() => Scrollable.ensureVisible(tester.element(find.byKey(const Key('benchArt_smithy_forge'))), alignment: 0.2));
          await tester.pump(const Duration(milliseconds: 60));
          await _shot(tester, '${n}_16_대장간_재료가화로로');
          flew = true;
        }
      }
      await tester.pump(const Duration(seconds: 2));
      await _mid(tester, find.byKey(const Key('benchArt_smithy_forge')), 0.2);
      await tester.pump(const Duration(milliseconds: 800));
      await _shot(tester, '${n}_17_대장간_화로_일하는중');
      await _done(tester);
      // 피피의 노점 (퀘스트 뒤 4칸)
      late AppController t;
      await tester.runAsync(() async {
        final c0 = await b53.opened();
        final s = c0.store as InMemoryRecordStore;
        await s.saveJson('jobs', awakened()['jobs'] as Map<String, dynamic>);
        final a3 = await s.loadJson('act3') ?? <String, dynamic>{};
        await s.saveJson('act3', {...a3, 'flags': {...((a3['flags'] as List?) ?? const []), 'stall'}.toList()});
        t = (await b52.start(s)).$1;
      });
      await _page(tester, TownScreen(key: UniqueKey(), controller: t));
      await tester.scrollUntilVisible(find.byKey(const Key('townStall')), 300, scrollable: find.byType(Scrollable).first);
      await _mid(tester, find.byKey(const Key('townStall')));
      await _shot(tester, '${n}_18_피피노점_기력물약없음');
      await _done(tester);
      // 직업 고르기 · 지도 (돋보기 없음)
      await _page(tester, Scaffold(body: SafeArea(child: JobPicker(key: UniqueKey(), controller: c, onPick: (_) {}))));
      await _settle(tester, 4);
      await _tapIf(tester, find.text('전투 6'));
      await _shot(tester, '${n}_19_직업고르기_전투');
      await _tapIf(tester, find.text('생산 5'));
      await _shot(tester, '${n}_20_직업고르기_생산');
      await _done(tester);
      await _page(tester, Scaffold(body: MapScreen(key: UniqueKey(), controller: c)));
      await _shot(tester, '${n}_21_지도_돋보기없음');
      await _done(tester);
    });
  }
}
