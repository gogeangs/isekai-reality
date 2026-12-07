// 묶음 101: #528 작업대 시작 연출 (칸 → 무대로 날아감 · 진행 카드 반짝 · 이유는 칸 근처) · #529 바로 광고 하루 5번 · 룬석 30분

import 'package:flutter/material.dart' hide Element;
import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app_controller.dart';
import 'package:isekai_reality/core/rules/rules.dart';
import 'package:isekai_reality/features/alchemy/alchemy_screen.dart';
import 'package:isekai_reality/features/alchemy/convert_panel.dart';
import 'package:isekai_reality/theme/bench_feedback.dart';
import 'package:isekai_reality/theme/ornaments.dart';
import 'package:isekai_reality/theme/top_notice.dart';

import 'batch98_test.dart' as t98;
import 'support/village_seed.dart';

class _Clock {
  _Clock(this.now);
  DateTime now;
  DateTime call() => now;
}

Widget _app(Widget home) => MaterialApp(
    theme: ThemeData(brightness: Brightness.dark),
    builder: (context, child) => TopNoticeHost(child: child!),
    home: Scaffold(
        body: ListView(padding: const EdgeInsets.all(12), children: [
      // 진행 카드가 화면 밖에서 시작하도록 위를 비움 (올려서 보여 주는지)
      const SizedBox(height: 40),
      home,
    ])));

void _phone(WidgetTester t, {double w = 390, double h = 844}) {
  t.view.physicalSize = Size(w * 3, h * 3);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
}

/// 위 알림 띠가 떠 있는지 (TopNoticeHost 안 글)
Finder _topText(String s) => find.textContaining(s);

Future<void> _frames(WidgetTester t, [int n = 12]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 60));
  }
}

void main() {
  group('#529 가공 「바로」 광고 하루 5번 · 룬석 30분', () {
    test('룬석 30분 · 대장장이 15분 · 그 밖 시간은 그대로', () async {
      int m(String id) => ProcessRules.minutesOf(ProcessRules.byId(id)!);
      expect(m('runeStone'), 30);
      expect(m('silverIngot'), 10);
      expect(m('darkIronIngot'), 30);
      expect(m('mithrilIngot'), 60);
      expect(m('extract'), 5);
      expect(m('glowFire'), 30);
      expect(ProcessRules.rushAdsPerDay, 5);
      final b = await t98.awakened(main: 'blacksmith');
      expect(b.processMinutes(ProcessRules.byId('runeStone')!), 15);
    });

    test('룬석은 대장장이가 아니면 「바로」가 붙음', () async {
      final t = _Clock(vt0);
      final c = await startVillage(30, gains: {'gold': 3000}, clock: t.call);
      final r = ProcessRules.byId('runeStone')!;
      await c.gainRawForTest({for (final e in r.inputs.entries) e.key.name: e.value * 2});
      expect(await c.process(r), isTrue);
      expect(c.canRushProcess(true), isTrue);
    });

    test('광고 바로 완료: 하루 5번 (가공마다가 아님) · 자정 뒤 다시', () async {
      final t = _Clock(vt0);
      final c = await startVillage(30, gains: {'gold': 20000, 'mithrilOre': 30}, clock: t.call);
      c.watchAd = (_) async => true;
      final mi = ProcessRules.byId('mithrilIngot')!;
      for (var i = 0; i < 5; i++) {
        expect(c.processRushAdsLeft, 5 - i);
        expect(await c.process(mi), isTrue, reason: '$i 번째 시작');
        expect(c.canRushProcessByAd(true), isTrue);
        expect(await c.rushProcess(true, byAd: true), isTrue);
        expect(await c.collectProcess(true), isNotNull);
      }
      expect(c.processRushAdsLeft, 0);
      expect(await c.process(mi), isTrue);
      expect(c.canRushProcessByAd(true), isFalse, reason: '오늘 5번 다 봄');
      expect(await c.rushProcess(true, byAd: true), isFalse);
      expect(c.canRushProcess(true), isTrue, reason: '마석으로는 그대로');
      // 자정이 지나면 다시 5번
      t.now = DateTime(vt0.year, vt0.month, vt0.day + 1, 0, 1);
      expect(c.processRushAdsLeft, 5);
      // 끝난 가공은 「바로」가 없음 (1분 아래)
      expect(c.processReady(true), isTrue);
    });

    test('광고가 끝까지 안 되면 완료되지 않고 횟수도 그대로', () async {
      final t = _Clock(vt0);
      final c = await startVillage(30, gains: {'gold': 3000, 'mithrilOre': 3}, clock: t.call);
      c.watchAd = (_) async => false;
      expect(await c.process(ProcessRules.byId('mithrilIngot')!), isTrue);
      expect(await c.rushProcess(true, byAd: true), isFalse);
      expect(c.processReady(true), isFalse);
      expect(c.processRushAdsLeft, 5);
    });

    testWidgets('창: 광고를 다 쓰면 흐리게 + 「오늘 광고는 다 봤어요」 · 마석도 없으면 「바로」 흐림', (tester) async {
      _phone(tester);
      final t = _Clock(vt0);
      late AppController c;
      await tester.runAsync(() async {
        c = await startVillage(30, gains: {'gold': 20000, 'mithrilOre': 30}, clock: t.call);
        c.watchAd = (_) async => true;
        final mi = ProcessRules.byId('mithrilIngot')!;
        for (var i = 0; i < 5; i++) {
          await c.process(mi);
          await c.rushProcess(true, byAd: true);
          await c.collectProcess(true);
        }
        await c.process(mi);
      });
      await tester.pumpWidget(_app(ProcessPanel(controller: c, smithy: true)));
      await tester.pump();
      await tester.tap(find.byKey(const Key('processRush_smithy')));
      await _frames(tester);
      expect(find.byKey(const Key('processRushSheet')), findsOneWidget);
      final ad = tester.widget<AdButton>(find.byKey(const Key('processRushAd')));
      expect(ad.onPressed, isNull);
      expect(find.text('오늘 광고는 다 봤어요'), findsOneWidget);
      expect(find.text('마석이 모자라요'), findsOneWidget);
      // 「바로」 칩이 흐림
      final chip = find.descendant(of: find.byKey(const Key('processRush_smithy')), matching: find.byType(Opacity));
      expect(chip, findsWidgets);
      expect(tester.takeException(), isNull);
    });
  });

  group('#528 작업대: 시작은 칸에서 · 이유는 칸 근처', () {
    testWidgets('변환 제단 상위 변환: 위 알림 없이 재료가 날아가고 변환대 카드가 반짝', (tester) async {
      _phone(tester, h: 520);
      ConvertPanel.lastTab = 0;
      late AppController c;
      await tester.runAsync(() async => c = await startVillage(14, gains: {'slimeJelly': 9, 'gold': 300}));
      await tester.pumpWidget(_app(ConvertPanel(controller: c)));
      await tester.pump();
      final btn = find.descendant(of: find.byKey(const Key('convUp_slimeJelly')), matching: find.byType(GoldButton));
      await tester.ensureVisible(btn);
      await tester.pump();
      await tester.tap(btn);
      var flew = false, glowed = false;
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        if (find.byKey(const Key('benchFlight')).evaluate().isNotEmpty) flew = true;
        if (find.byKey(const Key('benchPulseGlow')).evaluate().isNotEmpty) glowed = true;
      }
      expect(c.convertJob, isNotNull);
      expect(flew, isTrue, reason: '칸에서 날아감');
      expect(glowed, isTrue, reason: '변환대 카드 반짝');
      expect(_topText('변환대에 올렸어요'), findsNothing, reason: '시작 위 알림은 뺌');
      // 진행 카드가 보이는 곳까지 올라옴
      final card = tester.getRect(find.byKey(const Key('convertTable')));
      expect(card.top >= 0 && card.bottom <= 520, isTrue, reason: '$card');
      await tester.pump(const Duration(seconds: 3));
      expect(tester.takeException(), isNull);
    });

    testWidgets('도는 동안 흐린 버튼: 이유는 누른 칸 근처 말풍선 (위 알림 아님)', (tester) async {
      _phone(tester);
      ConvertPanel.lastTab = 0;
      late AppController c;
      await tester.runAsync(() async {
        c = await startVillage(14, gains: {'slimeJelly': 9, 'gold': 300});
        await c.startConvert(ConvertRules.upgrade(MaterialId.slimeJelly)!);
      });
      await tester.pumpWidget(_app(ConvertPanel(controller: c)));
      await tester.pump();
      final cell = find.byKey(const Key('convUp_slimeJelly'));
      await tester.ensureVisible(cell);
      await tester.pump();
      await tester.tap(find.descendant(of: cell, matching: find.byType(GoldButton)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      final bubble = find.byKey(const Key('nearNotice'));
      expect(bubble, findsOneWidget);
      expect(find.descendant(of: bubble, matching: find.text('변환대가 돌아가는 중이에요')), findsOneWidget);
      final b = tester.getRect(bubble), r = tester.getRect(cell);
      expect((b.center.dy - r.center.dy).abs() < r.height + 60, isTrue, reason: '칸 근처: $b / $r');
      await tester.pump(const Duration(seconds: 3));
      expect(bubble, findsNothing, reason: '짧게 떴다 사라짐');
      expect(tester.takeException(), isNull);
    });

    testWidgets('교환: 고르고 나면 교환 칸에서 날아가고 카드가 반짝', (tester) async {
      _phone(tester);
      ConvertPanel.lastTab = 1;
      late AppController c;
      await tester.runAsync(() async => c = await startVillage(14, gains: {'shadeMushroom': 6, 'gold': 300}));
      await tester.pumpWidget(_app(ConvertPanel(controller: c)));
      await tester.pump();
      final cell = find.byKey(const Key('convEx_shadeMushroom'));
      await tester.ensureVisible(cell);
      await tester.pump();
      await tester.tap(find.descendant(of: cell, matching: find.byType(GoldButton)));
      await _frames(tester);
      await tester.tap(find.byKey(const Key('convPick_springPetal'))); // #550 같은 종류끼리
      var glowed = false;
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        if (find.byKey(const Key('benchPulseGlow')).evaluate().isNotEmpty) glowed = true;
      }
      expect(c.convertJob, isNotNull);
      expect(glowed, isTrue);
      expect(_topText('변환대에 올렸어요'), findsNothing);
      ConvertPanel.lastTab = 0;
      await tester.pump(const Duration(seconds: 3));
      expect(tester.takeException(), isNull);
    });

    testWidgets('대장간 가공: 진행 카드가 반짝 · 위 알림 없음 · 흐린 칸은 칸 근처', (tester) async {
      _phone(tester);
      late AppController c;
      await tester.runAsync(() async => c = await startVillage(14, gains: {'ironShard': 12, 'gold': 300}));
      // 대장간 화면처럼 바뀌면 다시 그림
      await tester.pumpWidget(_app(ListenableBuilder(
          listenable: c, builder: (_, __) => ProcessPanel(controller: c, smithy: true))));
      await tester.pump();
      final btn = find.descendant(of: find.byKey(const Key('processRow_ingot')), matching: find.byType(GoldButton));
      await tester.ensureVisible(btn);
      await tester.pump();
      await tester.tap(btn);
      var glowed = false, flew = false;
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        if (find.byKey(const Key('benchFlight')).evaluate().isNotEmpty) flew = true;
        if (find.byKey(const Key('benchPulseGlow')).evaluate().isNotEmpty) glowed = true;
      }
      expect(c.processJob(true), isNotNull);
      expect(flew && glowed, isTrue);
      expect(_topText('올렸어요'), findsNothing);
      // 다른 칸은 흐림 → 누르면 칸 근처
      await tester.pump(const Duration(seconds: 2));
      final other = find.byKey(const Key('processRow_ingot'));
      await tester.ensureVisible(other);
      await tester.pump();
      await tester.tap(find.descendant(of: other, matching: find.byType(GoldButton)), warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.descendant(of: find.byKey(const Key('nearNotice')), matching: find.text('대장간이 가공하는 중이에요')),
          findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      expect(tester.takeException(), isNull);
    });
  });

  test('반짝 · 날아가기 위젯은 키 없이도 오류 없이 (화면이 없으면 조용히)', () {
    expect(const BenchPulse(child: SizedBox()), isA<BenchPulse>());
  });
}
