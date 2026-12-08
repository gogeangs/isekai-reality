// 묶음 108 화면: #559 바로 버튼 · #560 조합 의뢰 · #561 도감 재료 · #562 펫 간식 · #563 연금술사만 · #564 얼굴
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Element;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app_controller.dart';
import 'package:isekai_reality/core/models/pet_state.dart';
import 'package:isekai_reality/core/rules/rules.dart';
import 'package:isekai_reality/data/storage/record_store.dart';
import 'package:isekai_reality/features/alchemy/alchemy_screen.dart';
import 'package:isekai_reality/features/codex/codex_screen.dart';
import 'package:isekai_reality/features/map/map_screen.dart';
import 'package:isekai_reality/features/profile/profile_screen.dart';
import 'package:isekai_reality/features/village/board_screen.dart';
import 'package:isekai_reality/theme/app_colors.dart';
import 'package:isekai_reality/theme/ornaments.dart';
import 'package:isekai_reality/theme/top_notice.dart';

import 'batch52_test.dart' as b52;
import 'batch56_test.dart' as b56;
import 'batch94_test.dart' as t94;
import 'batch98_test.dart' as t98;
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
  File('build/screenshots/b108_$name.png')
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

Widget _panel(Widget child) => Scaffold(
      body: NightBackground(
        child: SafeArea(child: SingleChildScrollView(padding: const EdgeInsets.all(12), child: child)),
      ),
    );


class _Clock {
  _Clock(this.now);
  DateTime now;
  DateTime call() => now;
}

void main() {
  setUpAll(_loadFonts);
  setUp(() => b56.now = b52.t0);

  for (final d in _devices) {
    final n = d.$1;

    testWidgets('b108 $n: 바로 버튼만 · 조합 의뢰 3칸', (tester) async {
      _device(tester, d);
      for (final (cnt, mana, name) in [(3, 5, '01_원정세마리_바로만'), (2, 0, '02_원정_흐린바로')]) {
        late AppController c;
        await tester.runAsync(() async => c = await t94.expAccount(n: cnt, mana: mana, ads: mana > 0));
        await _page(tester, Scaffold(body: MapScreen(key: UniqueKey(), controller: c)));
        await _settle(tester, 3);
        if (cnt > 1) {
          await tester.tap(find.byKey(const Key('expeditionStrip')));
          await _settle(tester, 3);
        }
        await _shot(tester, '${n}_$name');
        await _done(tester);
      }
      // 공방 · 대장간 가공 진행 카드
      final t = _Clock(b52.t0);
      late AppController c;
      await tester.runAsync(() async {
        c = await startVillage(30, clock: t.call, gains: {'mithrilOre': 3, 'fireCore': 3, 'gold': 3000, 'manaStone': 5});
        await c.process(ProcessRules.byId('mithrilIngot')!);
        await c.process(ProcessRules.byId('glowFire')!);
      });
      await _page(tester, _panel(ProcessPanel(key: UniqueKey(), controller: c, smithy: true)));
      await _settle(tester, 3);
      await _shot(tester, '${n}_03_대장간가공_바로만');
      await _done(tester);
      await _page(tester, _panel(ProcessPanel(key: UniqueKey(), controller: c)));
      await _settle(tester, 3);
      await _shot(tester, '${n}_04_공방가공_바로만');
      await _done(tester);
      // 조합 의뢰 3칸 + 빈 칸 「다음 의뢰」
      await tester.runAsync(() async {
        await c.acceptErrand(0);
        await c.abandonErrand(1);
      });
      await _page(tester, BoardScreen(key: UniqueKey(), controller: c));
      await _settle(tester, 4);
      await _tapIf(tester, find.byKey(const Key('boardTab_errand')));
      await _shot(tester, '${n}_05_조합의뢰_3칸_다음의뢰');
      await _done(tester);
    });

    testWidgets('b108 $n: 도감 단계 재료 · 연금술사만 · 펫 간식 · 얼굴', (tester) async {
      _device(tester, d);
      for (final (tier, name) in [(3, '06_도감_3단계_은광석'), (5, '07_도감_5단계_미스릴_빛나는코어')]) {
        await _page(
            tester,
            Scaffold(
                body: CodexScreen(
                    key: UniqueKey(),
                    fieldTier: tier,
                    purifiedMonsters: const {MonsterId.fireSlime, MonsterId.harpy},
                    huntCounts: const {MonsterId.fireSlime: 12, MonsterId.harpy: 7})));
        await _settle(tester, 3);
        await _tapIf(tester, find.byKey(const Key('codexTile_fireSlime')));
        await _shot(tester, '${n}_$name');
        await _done(tester);
      }
      // 연금술사가 아닌 사람: 알던 치유의 물약 흐리게 · 펫 간식 그림
      late AppController w;
      await tester.runAsync(() async {
        final x = await t98.awakened();
        final store = x.store as InMemoryRecordStore;
        await store.saveJson('alchemy', x.alchemy.copyWith(discovered: [...x.alchemy.discovered, 'heal3', 'heal4', 'mana3', 'spiritPotion']).toJson());
        final p = PetState.fromJson((await store.loadJson('pets')) ?? const {});
        await store.saveJson('pets', p.copyWith(farewellAt: DateTime(2026, 11, 2)).toJson());
        w = (await b52.start(store)).$1;
      });
      await _page(tester, AlchemyScreen(key: UniqueKey(), controller: w));
      await _settle(tester, 4);
      await _tapIf(tester, find.byKey(const Key('recipeOpen')));
      await _shot(tester, '${n}_08_레시피책_연금술사만_펫간식');
      final lock = find.byKey(const Key('recipeLocked_heal3'));
      if (lock.evaluate().isNotEmpty) {
        await _mid(tester, lock, 0.5);
        await _shot(tester, '${n}_09_레시피책_흐린칸');
      }
      await _done(tester);
      // 얼굴: 프로필 큰 얼굴 · 작은 얼굴 (남 · 여)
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
      await _shot(tester, '${n}_10_얼굴_크기별');
      await _done(tester);
    });
  }
}
