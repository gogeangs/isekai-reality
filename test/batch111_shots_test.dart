// 묶음 111 화면: #567 걸음 주머니 우편 · #568 가방 · #570 · #571 3막 가게 · #575 호위 의뢰 · #576 펫 가져오기 · #577 지역 재료 창 · #579 동료 카드
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Element;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app_controller.dart';
import 'package:isekai_reality/core/models/act3_state.dart';
import 'package:isekai_reality/core/rules/rules.dart';
import 'package:isekai_reality/data/storage/record_store.dart';
import 'package:isekai_reality/core/models/board_state.dart';
import 'package:isekai_reality/core/models/daily_record.dart';
import 'package:isekai_reality/core/geo/geo.dart';
import 'package:isekai_reality/features/harvest/harvest_sheet.dart';
import 'package:isekai_reality/features/mail/mail_screen.dart';
import 'package:isekai_reality/features/town/bag_tab.dart';
import 'package:isekai_reality/features/village/board_screen.dart';
import 'package:isekai_reality/features/act3/ally_screens.dart';
import 'package:isekai_reality/features/act3/region_screens.dart';
import 'package:isekai_reality/features/alchemy/convert_panel.dart';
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
  File('build/screenshots/b111_$name.png')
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

Future<void> _tapIf(WidgetTester tester, Finder f, [int settle = 4]) async {
  if (f.evaluate().isEmpty) return;
  await tester.tap(f.first, warnIfMissed: false);
  await _settle(tester, settle);
}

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

    testWidgets('b111 $n: 동료 카드 높이 · 호위 의뢰', (tester) async {
      _device(tester, d);
      late AppController c;
      await tester.runAsync(() async => c = await _a3(
          edit: (s) => s.copyWith(allies: [
                ...s.allies,
                AllyData(id: 'a91', race: 'elf', job: 'archer', name: '토리', level: 20, joinLevel: 1, star: 2,
                    traits: const ['brave', 'waterHand']),
                _adv('a92', '보라', 4, level: 22),
                _adv('a93', '하늘', 1, level: 18),
              ])));
      await _page(tester, Scaffold(body: NightBackground(child: SafeArea(child: SingleChildScrollView(child: AllyTab(key: UniqueKey(), controller: c))))));
      await _settle(tester, 4);
      await _mid(tester, find.byKey(const Key('allyRow_a91')), 0.35);
      await _shot(tester, '${n}_01_동료카드_같은높이');
      await _done(tester);
      // 게시판 조합 의뢰에 호위 의뢰
      await tester.runAsync(() async {
        final b = c.board;
        await c.store.saveJson('board', b.copyWith(slots: [const ErrandSlot(templateId: 'escort'), for (final x in b.slots.skip(1)) x.templateId == 'escort' ? const ErrandSlot(templateId: 'rat3') : x]).toJson());
        c = (await b52.start(c.store as InMemoryRecordStore)).$1;
      });
      await _page(tester, BoardScreen(key: UniqueKey(), controller: c));
      await _settle(tester, 4);
      await _tapIf(tester, find.byKey(const Key('boardTab_errand')));
      await _mid(tester, find.byKey(const Key('errandNote_0')), 0.4);
      await _shot(tester, '${n}_02_게시판_호위의뢰');
      await _tapIf(tester, find.byKey(const Key('errandNote_0')));
      await _shot(tester, '${n}_03_호위의뢰_상세');
      await _tapIf(tester, find.byKey(const Key('errandAccept_0')));
      await _tapIf(tester, find.byKey(const Key('escortAlly_a91')), 2);
      await _tapIf(tester, find.byKey(const Key('escortAlly_a92')), 2);
      await _shot(tester, '${n}_04_호위_동료고르기');
      await _tapIf(tester, find.byKey(const Key('escortGo')), 8);
      await _done(tester);
      await _page(tester, BoardScreen(key: UniqueKey(), controller: c));
      await _settle(tester, 4);
      await _tapIf(tester, find.byKey(const Key('boardTab_errand')));
      await _mid(tester, find.byKey(const Key('errandNote_0')), 0.4);
      await _shot(tester, '${n}_05_호위중');
      await _done(tester);
    });

    testWidgets('b111 $n: 3막 가게 여정 특가 · 장비 상세', (tester) async {
      _device(tester, d);
      late AppController c;
      await tester.runAsync(() async => c = await _a3(
          edit: (s) => s.copyWith(
                region: Region.selenia.index,
                flags: {...s.flags, 'lamp', 'stall', 'reach:selenia', 'selenia:arrive', 'selenia:lamp'},
              )));
      final sel = RegionRules.all.first;
      await _page(tester, RegionTownScreen(key: UniqueKey(), controller: c, region: sel));
      await _settle(tester, 4);
      await _tapIf(tester, find.byKey(const Key('regionInn')));
      await _mid(tester, find.byKey(const Key('townStall')), 0.15);
      await _shot(tester, '${n}_06_마을가게_여정특가');
      await _tapIf(tester, find.byKey(const Key('stockInfo_0')));
      await _shot(tester, '${n}_07_진열장비_상세');
      await _done(tester);
    });

    testWidgets('b111 $n: 걸음 주머니 우편 · 가방 · 지역 재료 · 펫 가져오기', (tester) async {
      _device(tester, d);
      late AppController c;
      await tester.runAsync(() async {
        final c0 = await _a3();
        await c0.admitBagForTest(const {'pouch': 3});
        c = (await b52.start(c0.store as InMemoryRecordStore)).$1;
      });
      await _page(tester, MailScreen(key: UniqueKey(), controller: c));
      await _settle(tester, 4);
      await _shot(tester, '${n}_08_우편_걸음주머니');
      final pm = c.mail.mails.firstWhere((m) => (m.gifts['pouch'] ?? 0) > 0);
      await _tapIf(tester, find.byKey(Key('mailRow_${pm.id}')));
      await _shot(tester, '${n}_09_걸음주머니_열기');
      await _tapIf(tester, find.byKey(const Key('mailPouchOne')), 6);
      await _shot(tester, '${n}_10_하나열기');
      await _done(tester);
      await _page(tester, Scaffold(body: BagTab(key: UniqueKey(), controller: c)));
      await _settle(tester, 4);
      await _shot(tester, '${n}_11_가방_골라서버리기없음');
      await _done(tester);
      // 지역 재료 창 (멀리) · 펫 보내 가져오기
      const here = GeoPoint(37.3219, 126.8309);
      await tester.runAsync(() => c.handleFix(const LocationFix(point: here)));
      final day = DailyRecord.dayKeyOf(c.now);
      final spot = HarvestSpot(id: 'a3mat-selenia-$day', kind: HarvestKind.relic, point: const GeoPoint(37.3270, 126.8309));
      await _page(tester, _opener((ctx) => showHarvestSheet(ctx, c, spot)));
      await _tapIf(tester, find.byKey(const Key('open')), 5);
      await _shot(tester, '${n}_12_지역재료_멀리_펫보내기');
      await _tapIf(tester, find.byKey(const Key('fetchSend')), 5);
      await _shot(tester, '${n}_13_펫고르기');
      final pet = c.pets.pets.first.uid;
      await _tapIf(tester, find.byKey(Key('fetchPet_$pet')), 6);
      await _shot(tester, '${n}_14_가지러감');
      await _done(tester);
      await _page(tester, _opener((ctx) => showHarvestSheet(ctx, c, spot)));
      await _tapIf(tester, find.byKey(const Key('open')), 5);
      await _shot(tester, '${n}_15_가지러가는중_바로');
      await _done(tester);
    });
  }
}
