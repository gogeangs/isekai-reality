// 묶음 107 화면: #550 교환 · #548 약관 · #554 지난 지역 · #555 하루 진열 · #556 동료 별 · #557 동료 훈련
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Element;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app_controller.dart';
import 'package:isekai_reality/core/models/act3_state.dart';
import 'package:isekai_reality/core/rules/rules.dart';
import 'package:isekai_reality/data/health/health_source.dart';
import 'package:isekai_reality/data/storage/record_store.dart';
import 'package:isekai_reality/features/act3/act3_screen.dart';
import 'package:isekai_reality/features/act3/act3_town.dart';
import 'package:isekai_reality/features/act3/ally_screens.dart';
import 'package:isekai_reality/features/act3/region_screens.dart';
import 'package:isekai_reality/features/alchemy/convert_panel.dart';
import 'package:isekai_reality/features/legal/legal_screen.dart';
import 'package:isekai_reality/features/village/ally_training.dart';
import 'package:isekai_reality/features/village/tavern_screen.dart';
import 'package:isekai_reality/features/village/training_screen.dart';
import 'package:isekai_reality/theme/ornaments.dart';
import 'package:isekai_reality/theme/top_notice.dart';

import 'batch52_test.dart' as b52;
import 'batch56_test.dart' as b56;
import 'batch95_test.dart' as t95;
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
  File('build/screenshots/b107_$name.png')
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






Widget _opener(void Function(BuildContext) open, {Widget? behind}) => Scaffold(
    body: Builder(
        builder: (ctx) => Stack(children: [
              if (behind != null) Positioned.fill(child: behind),
              Center(child: TextButton(key: const Key('open'), onPressed: () => open(ctx), child: const Text(''))),
            ])));

Future<void> _openTap(WidgetTester tester, Widget opener) async {
  await _page(tester, opener);
  await tester.tap(find.byKey(const Key('open')));
  await _settle(tester, 5);
}

Future<void> _tapIf(WidgetTester tester, Finder f, [int settle = 4]) async {
  if (f.evaluate().isEmpty) return;
  await tester.tap(f.first, warnIfMissed: false);
  await _settle(tester, settle);
}

Widget _panel(Widget child) => Scaffold(
      body: NightBackground(
        child: SafeArea(child: SingleChildScrollView(padding: const EdgeInsets.all(12), child: child)),
      ),
    );

/// 3막 계정 (금화 넉넉 · [edit] 로 기록 바꿈)
Future<AppController> _a3({Act3State Function(Act3State)? edit}) async {
  final c0 = await t95.act3With();
  await c0.gainRawForTest({'gold': 20000});
  final s = edit?.call(c0.act3) ?? c0.act3;
  await c0.store.saveJson('act3', s.toJson());
  return (await b52.start(c0.store as InMemoryRecordStore)).$1;
}

AllyData _adv(String id, String name, int star, {int level = 20, List<int> stats = const [12, 12, 12, 12]}) =>
    AllyData(id: id, race: 'elf', job: 'archer', name: name, level: level, joinLevel: 1, star: star, stats: stats,
        traits: const ['brave']);

void main() {
  setUpAll(_loadFonts);
  setUp(() {
    b56.now = b52.t0;
    ConvertPanel.lastTab = 0;
  });

  for (final d in _devices) {
    final n = d.$1;

    testWidgets('b107 $n: 공방 교환 같은 종류끼리 · 약관', (tester) async {
      _device(tester, d);
      late AppController c;
      await tester.runAsync(() async => c = await startVillage(30, gains: {
            'slimeJelly': 8, 'fireJelly': 5, 'ratHide': 6, 'batWing': 4, 'herb': 12, 'fireCore': 3, 'gold': 3000,
          }));
      ConvertPanel.lastTab = 1;
      await _page(tester, _panel(ConvertPanel(key: UniqueKey(), controller: c)));
      await _settle(tester, 3);
      await _shot(tester, '${n}_01_교환_같은종류');
      await _tapIf(tester, find.descendant(of: find.byKey(const Key('convEx_slimeJelly')), matching: find.byType(GestureDetector)).first);
      expect(find.byKey(const Key('convSameKind')), findsOneWidget);
      await _shot(tester, '${n}_02_교환_젤리끼리');
      await _done(tester);
      ConvertPanel.lastTab = 0;
      for (final (kind, file, target, name) in [
        (LegalKind.location, 'location_terms', '6개월', '03_위치약관_제6조'),
        (LegalKind.privacy, 'privacy', '세계 · 길드 · 연맹 · 친구 1:1', '04_처리방침_대화방'),
        (LegalKind.terms, 'terms', '제11조', '05_이용약관_제11조'),
        (LegalKind.operation, 'operation', '대화 제재', '06_운영정책_대화'),
      ]) {
        await tester.runAsync(() => rootBundle.loadString('assets/legal/$file.txt'));
        await _page(tester, LegalScreen(doc: LegalDoc.of(kind)));
        for (var i = 0; i < 5; i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
          await tester.pump();
        }
        final all = find.textContaining(target, findRichText: true);
        for (var k = 0; k < 80 && all.evaluate().isEmpty; k++) {
          await tester.drag(find.byType(Scrollable).first, const Offset(0, -300), warnIfMissed: false);
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(all, findsWidgets, reason: target);
        await _mid(tester, all.first, 0.3);
        await _shot(tester, '${n}_$name');
        await _done(tester);
      }
    });

    testWidgets('b107 $n: 3막 지난 지역 · 하루 진열', (tester) async {
      _device(tester, d);
      late AppController c;
      await tester.runAsync(() async => c = await _a3(
          edit: (s) => s.copyWith(
                region: Region.elowin.index,
                flags: {...s.flags, 'lamp', 'stall', 'selenia:lamp', 'reach:selenia', 'reach:elowin', 'selenia:arrive', 'elowin:arrive'},
              )));
      await _page(tester, Act3Screen(key: UniqueKey(), controller: c));
      await _tapIf(tester, find.byKey(const Key('act3Tab_2')));
      await _shot(tester, '${n}_07_세계_지난지역가기');
      await _tapIf(tester, find.byKey(const Key('region_selenia')));
      await _shot(tester, '${n}_08_세계_확인창');
      await _tapIf(tester, find.byKey(const Key('travelYes')), 6);
      await _done(tester);
      expect(c.inPastRegion, isTrue);
      await _page(tester, Act3Screen(key: UniqueKey(), controller: c));
      await _settle(tester, 4);
      await _shot(tester, '${n}_09_지난지역_기력줄');
      await _tapIf(tester, find.byKey(const Key('act3Tab_2')));
      await _shot(tester, '${n}_10_세계_돌아가기');
      await _done(tester);
      // 지난 지역 가게 (셀레니아 · 등불 뒤 장비 칸 셋)
      final sel = RegionRules.all.first;
      await _page(tester, RegionTownScreen(key: UniqueKey(), controller: c, region: sel));
      await _settle(tester, 4);
      await _tapIf(tester, find.byKey(const Key('regionInn')));
      await _mid(tester, find.byKey(const Key('townStall')), 0.15);
      await _shot(tester, '${n}_11_셀레니아_하루진열');
      await _tapIf(tester, find.byKey(const Key('stockBuy_0')));
      await _shot(tester, '${n}_12_진열_장비사기창');
      await _tapIf(tester, find.byKey(const Key('stockBuyYes')), 6);
      await _tapIf(tester, find.byKey(const Key('stockBuy_10')));
      await _shot(tester, '${n}_13_진열_재료묶음창');
      await _tapIf(tester, find.byKey(const Key('stockBuyYes')), 6);
      await _mid(tester, find.byKey(const Key('townStall')), 0.15);
      await _shot(tester, '${n}_14_진열_다팔렸어요');
      await _done(tester);
      // 피피 노점 (진열대 → 장비 셋)
      await tester.runAsync(() => c.travelTo(Region.baldrin));
      await _page(tester, TownScreen(key: UniqueKey(), controller: c));
      await _settle(tester, 4);
      await _mid(tester, find.byKey(const Key('townStall')), 0.15);
      await _shot(tester, '${n}_15_피피노점_하루진열');
      await _done(tester);
    });

    testWidgets('b107 $n: 동료 별 · 뽑기 빛', (tester) async {
      _device(tester, d);
      late AppController c;
      await tester.runAsync(() async => c = await _a3(
          edit: (s) => s.copyWith(allies: [
                ...s.allies,
                _adv('a81', '미나', 5, stats: const [17, 16, 18, 15]),
                _adv('a82', '토리', 4, stats: const [14, 13, 15, 12]),
                _adv('a83', '하랑', 3, stats: const [12, 11, 13, 10]),
                _adv('a84', '보리', 1, stats: const [7, 9, 8, 6]),
              ], tickets: 3)));
      await _page(tester, TavernScreen(key: UniqueKey(), controller: c, allyTab: true));
      await _settle(tester, 4);
      await _shot(tester, '${n}_16_동료카드_별');
      await _tapIf(tester, find.byKey(const Key('allyRow_a81')));
      await _shot(tester, '${n}_17_동료상세_별5');
      await _done(tester);
      for (final id in ['a84', 'a82', 'a81']) {
        final a = c.act3.ally(id)!;
        await _openTap(tester, _opener((ctx) => showDialog<void>(context: ctx, builder: (_) => RecruitResultDialog(controller: c, first: a))));
        await tester.pump(const Duration(milliseconds: 900));
        await _shot(tester, '${n}_18_뽑기결과_별${c.allyStar(a)}');
        await tester.pump(const Duration(seconds: 8));
        await _done(tester);
      }
      await _page(tester, TavernScreen(key: UniqueKey(), controller: c, allyTab: true));
      await _settle(tester, 3);
      await _tapIf(tester, find.byKey(const Key('oddsButton')));
      await _tapIf(tester, find.textContaining('확률'));
      await _shot(tester, '${n}_19_모집확률');
      await _done(tester);
    });

    testWidgets('b107 $n: 훈련장 동료 훈련', (tester) async {
      _device(tester, d);
      var now = b52.t0;
      late AppController c;
      await tester.runAsync(() async {
        final c0 = await _a3(
            edit: (s) => s.copyWith(allies: [
                  ...s.allies,
                  _adv('a81', '미나', 4, stats: const [14, 13, 15, 12]),
                  _adv('a82', '토리', 2, stats: const [9, 10, 11, 9]),
                ], party: ['a81']));
        c = AppController(
            store: c0.store, health: FakeHealthSource(stepsByDay: const {}), clock: () => now, random: math.Random(3))
          ..mailSources = const [];
        await c.init();
      });
      await _page(tester, TrainingScreen(key: UniqueKey(), controller: c, tab: 4));
      await _settle(tester, 4);
      await _shot(tester, '${n}_20_동료훈련_고르기');
      await _tapIf(tester, find.byKey(const Key('trainAllyGo_a81')));
      await _shot(tester, '${n}_21_동료훈련_파티에서빼기');
      await _tapIf(tester, find.byKey(const Key('allyTrainPartyYes')), 6);
      await _shot(tester, '${n}_22_동료훈련_훈련중');
      await _done(tester);
      await _page(tester, TavernScreen(key: UniqueKey(), controller: c, allyTab: true));
      await _settle(tester, 4);
      await _shot(tester, '${n}_23_동료카드_훈련중');
      await _done(tester);
      now = now.add(const Duration(hours: 8, minutes: 1));
      await _page(tester, TrainingScreen(key: UniqueKey(), controller: c, tab: 4));
      await _settle(tester, 4);
      await _shot(tester, '${n}_24_동료훈련_데려오기');
      await _done(tester);
      for (final r in const [
        AllyTrainResult(id: 'a81', name: '미나', levelUp: true, stat: 0, statPlus: 1),
        AllyTrainResult(id: 'a81', name: '미나', levelUp: true, skill: '함성'),
        AllyTrainResult(id: 'a81', name: '미나', levelUp: false),
      ]) {
        await _openTap(tester, _opener((ctx) => showAllyTrainResult(ctx, c, r)));
        await tester.pump(const Duration(milliseconds: 450));
        await _shot(tester, '${n}_25_훈련결과_${r.skill != null ? '스킬' : r.stat != null ? '능력치' : '보통'}');
        await tester.pump(const Duration(seconds: 4));
        await _done(tester);
      }
    });
  }
}
