// 묶음 115 화면: 구름 미로 · 떠돌이 상인 · 알 부화 · 수리 도구 칸 · 대장간 가공 알림 · 승객 모드 · 게시판 모래시계 · 도감 새 몬스터
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Element;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app_controller.dart';
import 'package:isekai_reality/core/models/pet_state.dart';
import 'package:isekai_reality/core/geo/geo.dart';
import 'package:isekai_reality/features/village/board_screen.dart';
import 'package:isekai_reality/features/smithy/smithy_screen.dart';
import 'package:isekai_reality/core/rules/rules.dart';
import 'package:isekai_reality/features/alchemy/convert_panel.dart';
import 'package:isekai_reality/theme/ornaments.dart';
import 'package:isekai_reality/theme/top_notice.dart';

import 'batch52_test.dart' as b52;
import 'batch56_test.dart' as b56;
import 'batch51_test.dart' as b51;

import 'package:isekai_reality/core/models/gather_state.dart';
import 'package:isekai_reality/core/models/highland_state.dart';
import 'package:isekai_reality/features/highland/highland_screen.dart';
import 'package:isekai_reality/features/town/bag_tab.dart';
import 'package:isekai_reality/features/drive/drive_overlay.dart';
import 'package:isekai_reality/features/codex/codex_screen.dart';
import 'batch50_test.dart' as b50;
import 'batch83_test.dart' as t83;
import 'batch114_shots_test.dart' as s114;
import 'package:isekai_reality/core/models/harvest_state.dart';
import 'package:isekai_reality/core/models/board_state.dart';
import 'package:isekai_reality/core/models/alchemy_state.dart';
import 'package:isekai_reality/data/storage/record_store.dart';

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
  File('build/screenshots/b115_$name.png')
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

/// 판 위 칸을 누름 (마름모 가운데)
Future<void> _tapCell(WidgetTester tester, int i) async {
  final f = find.byKey(Key('skyTile_$i'));
  if (f.evaluate().isEmpty) return;
  final r = tester.getRect(f);
  await tester.tapAt(r.topCenter + Offset(0, r.height / 3));
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
  await _settle(tester, 4);
}

/// [b] 판에서 입구 → [to] 까지 (문 포함) 밝힌 칸 목록
List<int> _pathTo(SkyBoard b, int to) {
  final prev = <int, int>{};
  final q = [b.entrance];
  final seen = {b.entrance};
  for (var k = 0; k < q.length; k++) {
    for (final j in [...b.neighbors4(q[k]), if (b.doors[q[k]] != null) b.doors[q[k]]!]) {
      if (seen.add(j)) {
        prev[j] = q[k];
        q.add(j);
      }
    }
  }
  final out = <int>[];
  var s = to;
  while (s != b.entrance) {
    out.add(s);
    s = prev[s]!;
  }
  return [b.entrance, ...out.reversed];
}

Future<AppController> _island(WidgetTester tester, Isle isle, {SkyClimb Function(String slot)? climb, Map<String, int> mats = const {'skyFeather': 3}, bool guide = true}) async {
  late AppController c;
  await tester.runAsync(() async {
    b50.now = b50.am.add(const Duration(minutes: 5));
    final slot = HighlandRules.slotAt(b50.now)!.slot;
    c = await t83.onIsland(isle: isle, mats: mats, climb: climb?.call(slot), guideSeen: guide);
  });
  return c;
}

Widget _opener(String key, Future<void> Function(BuildContext) open) => Builder(
    builder: (context) => Scaffold(
          body: Center(child: TextButton(key: Key(key), onPressed: () => open(context), child: const Text('열기'))),
        ));

void main() {
  setUpAll(() async {
    AppText.bodyFamily = 'Roboto'; // 시험 화면에서 단추 글자도 한글 글꼴로
    await _loadFonts();
  });
  setUp(() {
    b56.now = b52.t0;
    ConvertPanel.lastTab = 0;
  });

  for (final d in _devices) {
    final n = d.$1;

    testWidgets('b115 $n: 구름 미로', (tester) async {
      _device(tester, d);
      // 1층 처음 (안내 · 작은 지도 · 바람 「＋」)
      var c = await _island(tester, Isle.wind, guide: false);
      await _page(tester, HighlandScreen(key: UniqueKey(), controller: c));
      await _tapIf(tester, find.byKey(const Key('skyClimb')), 8);
      await _shot(tester, '${n}_01_구름미로_1층_첫화면');
      final b = c.skyBoard!;
      await _tapCell(tester, b.neighbors4(b.entrance).first);
      await _settle(tester, 4);
      await _shot(tester, '${n}_02_문_안내');
      await _done(tester);
      // 문을 처음 밝힘 → 「문이다!」 · 「들어가기」
      const seed = 21;
      final b1 = SkyBoard.generate(seed, 1);
      final door = b1.doors.keys.firstWhere((x) => b1.isletOf(x) == 0);
      final path = _pathTo(b1, door);
      c = await _island(tester, Isle.wind,
          climb: (s) => SkyClimb(slot: s, seed: seed, wind: 20, opened: path.sublist(0, path.length - 1), hero: path[path.length - 2]));
      await _page(tester, HighlandScreen(key: UniqueKey(), controller: c));
      await _tapCell(tester, door);
      await _shot(tester, '${n}_03_문_처음_밝힘');
      // 들어가기 → 다른 조각 섬
      await _tapCell(tester, door);
      await _settle(tester, 6);
      await _shot(tester, '${n}_04_문_지나_다른섬');
      // 깃털로 바람 채우기 창
      await _tapIf(tester, find.byKey(const Key('skyRefill')));
      await _shot(tester, '${n}_05_깃털로_바람채우기');
      await _tapIf(tester, find.byKey(const Key('skyRefillOk')));
      await _shot(tester, '${n}_06_바람_채움');
      await _done(tester);
      // 깃털이 없을 때
      c = await _island(tester, Isle.wind,
          mats: const {},
          climb: (s) => SkyClimb(slot: s, seed: seed, wind: 3, opened: [b1.entrance], hero: b1.entrance));
      await _page(tester, HighlandScreen(key: UniqueKey(), controller: c));
      await _tapIf(tester, find.byKey(const Key('skyRefill')));
      await _shot(tester, '${n}_07_깃털없음');
      await _done(tester);
      // 3층 둥지 섬 (상자 · 몬스터) · 작은 지도에 여러 섬
      final b3 = SkyBoard.generate(seed, 3, isle: Isle.ice);
      final nest = b3.nest!;
      final route = _pathTo(b3, b3.chest!);
      final open3 = {...route, for (final i in b3.cellsOf(nest)) if (b3.monsterAt(i) == null) i}.toList();
      c = await _island(tester, Isle.ice,
          climb: (s) => SkyClimb(slot: s, seed: seed, floor: 3, wind: 18, opened: open3, hero: b3.chest!, shards: 2));
      await _page(tester, HighlandScreen(key: UniqueKey(), controller: c));
      await _shot(tester, '${n}_08_3층_둥지섬_상자');
      // 둥지 몬스터를 밝혀 싸움
      final mon = b3.monsters.keys.firstWhere((i) => b3.isletOf(i) == nest);
      await _tapCell(tester, mon);
      await _settle(tester, 6);
      for (var i = 0; i < 3; i++) {
        await tester.pump(const Duration(milliseconds: 950));
      }
      await _shot(tester, '${n}_09_구름몬스터_싸움');
      await _done(tester);
      // 2층 계단 섬까지 (작은 지도: 세 섬 · 「?」 문)
      final b2 = SkyBoard.generate(seed, 2, isle: Isle.thunder);
      final r2 = _pathTo(b2, b2.goal);
      c = await _island(tester, Isle.thunder,
          climb: (s) => SkyClimb(slot: s, seed: seed, floor: 2, wind: 9, opened: r2, hero: b2.goal, shards: 1));
      await _page(tester, HighlandScreen(key: UniqueKey(), controller: c));
      await _shot(tester, '${n}_10_2층_계단섬');
      await _done(tester);
    });

    testWidgets('b115 $n: 떠돌이 상인 · 알 부화 · 승객 모드', (tester) async {
      _device(tester, d);
      final store = b51.account(mats: {'dewHerb': 2});
      await tester.runAsync(() => store.saveJson('gather', GatherState(
            day: '2026-11-16',
            merchantUntil: b51.t0.add(const Duration(minutes: 25)),
            merchantLat: b51.home.lat + 0.0004,
            merchantLng: b51.home.lng,
            offers: {
              MaterialId.dewHerb.name: 60,
              MaterialId.ironShard.name: 60,
              MaterialId.ratHide.name: 60,
              MerchantRules.specialKey(MerchantSpecial.whetstone): MerchantSpecial.whetstone.price,
            },
            meets: 1,
            requestMat: MaterialId.dewHerb.name,
            requestTarget: 3,
            requestLevel: 12,
          ).toJson()));
      late AppController c;
      await tester.runAsync(() async {
        c = await b51.start(store);
        await c.gainRawForTest({'gold': 3000});
        await c.handleFix(const LocationFix(point: b51.home));
      });
      await _page(tester, _opener('openMerchant', (ctx) => showMerchantSheet(ctx, c)));
      await _tapIf(tester, find.byKey(const Key('openMerchant')));
      await _shot(tester, '${n}_20_떠돌이상인');
      await _mid(tester, find.byKey(const Key('merchantRequest')));
      await _shot(tester, '${n}_21_상인의부탁');
      await _done(tester);

      // 알 부화 (#607)
      final es = b51.account();
      final raw = await tester.runAsync(() => es.loadJson('pets'));
      await tester.runAsync(() => es.saveJson('pets', {
            ...raw!,
            'eggs': [
              PetEgg(id: 'e1', incubatedAt: b51.t0.subtract(const Duration(hours: 4))).toJson(),
            ],
            'nextId': 9,
          }));
      late AppController e;
      await tester.runAsync(() async => e = await b51.start(es));
      final egg = e.pets.eggs.single;
      await _page(tester, _opener('openEgg', (ctx) => showBagEntry(ctx, e, EggEntry(egg))));
      await _tapIf(tester, find.byKey(const Key('openEgg')));
      await _shot(tester, '${n}_22_알부화');
      await _done(tester);

      // 승객 모드 표시 · 끄기 창 (#601)
      await _page(tester, Scaffold(
          body: Stack(children: [
        Positioned(top: 60, left: 16, child: PassengerBadge(onTap: () {})),
        Center(child: Builder(builder: (ctx) => TextButton(key: const Key('openEnd'), onPressed: () => askEndPassenger(ctx, c), child: const Text('열기')))),
      ])));
      await _shot(tester, '${n}_23_승객모드_표시');
      await _tapIf(tester, find.byKey(const Key('openEnd')));
      await _shot(tester, '${n}_24_승객모드_끄기창');
      await _done(tester);
    });

    testWidgets('b115 $n: 대장간 가공 알림 · 수리 도구 칸 · 사냥 장비 · 게시판 · 도감', (tester) async {
      _device(tester, d);
      late AppController c;
      await tester.runAsync(() async => c = await s114smithy());
      await _page(tester, SmithyScreen(key: UniqueKey(), controller: c));
      await _shot(tester, '${n}_30_대장간_첫화면');
      await _page(tester, SmithyFnScreen(key: UniqueKey(), controller: c, fn: SmithyFn.repair));
      await _mid(tester, find.byKey(const Key('group_tools')));
      await _shot(tester, '${n}_31_수리_채집도구칸');
      await _tapIf(tester, find.byKey(const Key('toolCell_pickaxe')));
      await _shot(tester, '${n}_32_도구창');
      await _done(tester);
      await _page(tester, SmithyFnScreen(key: UniqueKey(), controller: c, fn: SmithyFn.craft));
      await _shot(tester, '${n}_33_제작');
      await _done(tester);
      // 게시판 빈 칸 모래시계 (#608)
      await _page(tester, BoardScreen(key: UniqueKey(), controller: c));
      await _tapIf(tester, find.byKey(const Key('boardTab_errand')));
      await _mid(tester, find.byKey(const Key('errandHourglass')));
      await _shot(tester, '${n}_34_게시판_모래시계');
      await _done(tester);
      // 도감: 새 몬스터 · 전리품
      await _page(tester, Scaffold(body: CodexScreen(
          key: UniqueKey(),
          purifiedMonsters: {MonsterId.frostWolf, MonsterId.marshToad, MonsterId.stormHawk, MonsterId.cloudSheep, MonsterId.labSpider},
          highlandOpen: true,
          fieldTier: 3)));
      await _mid(tester, find.byKey(const Key('codexGroup_필드')), 0.1);
      await _shot(tester, '${n}_35_도감');
      await _tapIf(tester, find.text('늪 두꺼비'));
      await _shot(tester, '${n}_36_도감_늪두꺼비_전리품');
      await _done(tester);
    });
  }
}

/// 대장간 계정: 장비 여럿 (묶음 114 시험 계정) · 채집 도구 다섯 (하나는 부서짐) · 다 된 가공
Future<AppController> s114smithy() async {
  final c0 = await s114.smithyAccount();
  final store = c0.store as InMemoryRecordStore;
  final h = await store.loadJson('harvest') ?? const <String, dynamic>{};
  await store.saveJson('harvest', {
    ...h,
    ...HarvestState(
      granted: true,
      tools: const {'sickle': 30, 'pickaxe': 0, 'axe': 18, 'rod': 8, 'brush': 25},
      tiers: const {'sickle': 1},
      elements: const {'rod': 'water'},
    ).toJson(),
  });
  final a = await store.loadJson('alchemy') ?? const <String, dynamic>{};
  await store.saveJson('alchemy', {
    ...a,
    'process': {
      'smithy': ProcessJob(
              recipe: 'ingot',
              output: MaterialId.ironIngot.name,
              count: 1,
              startedAt: b52.t0.subtract(const Duration(hours: 2)),
              readyAt: b52.t0.subtract(const Duration(minutes: 5)))
          .toJson(),
    },
  });
  await store.saveJson('board', BoardState(day: '2026-11-17', slots: [
    const ErrandSlot(templateId: 'slime3'),
    ErrandSlot(readyAt: b52.t0.add(const Duration(minutes: 75))),
    const ErrandSlot(templateId: 'deliver:ratHide'),
  ]).toJson());
  return (await b52.start(store)).$1;
}
