// 묶음 94: #474 보석 길(수호자 = 섬 속성 · 독은 숨은 보스) · #469 작업대 받기 버튼 · #470 노점 격자 ·
// #471 전투 칸 번호 · #472 팔기 장비 순서 · #473 원정 「바로」 버튼

import 'package:flutter/material.dart' hide Element;
import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app_controller.dart';
import 'package:isekai_reality/core/models/armory.dart';
import 'package:isekai_reality/core/models/highland_state.dart';
import 'package:isekai_reality/core/models/vitals.dart';
import 'package:isekai_reality/core/rules/rules.dart';
import 'package:isekai_reality/data/storage/record_store.dart';
import 'package:isekai_reality/features/act3/act3_town.dart';
import 'package:isekai_reality/features/alchemy/alchemy_screen.dart';
import 'package:isekai_reality/features/jobs/skill_screen.dart';
import 'package:isekai_reality/features/map/expedition_sheet.dart';
import 'package:isekai_reality/features/town/sell_sheet.dart' show SellGroup;
import 'package:isekai_reality/features/town/shop_screen.dart';
import 'package:isekai_reality/features/village/board_parchment.dart' show EqualHeightRow;
import 'package:isekai_reality/theme/top_notice.dart';

import 'batch52_test.dart' as b52;
import 'batch53_test.dart' as b53;
import 'batch56_test.dart' as b56;
import 'batch83_test.dart' as b83;
import 'batch85_test.dart' show awakened;
import 'batch93_test.dart' as t93;
import 'support/village_seed.dart';

Widget _app(Widget home) => MaterialApp(
    theme: ThemeData(brightness: Brightness.dark),
    builder: (context, child) => TopNoticeHost(child: child!),
    home: home);

void _phone(WidgetTester t, {double w = 390}) {
  t.view.physicalSize = Size(w * 3, 844 * 3);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
}

/// 섬 [isle] 수호자를 쓰러뜨린 결과
Future<SkyResult> guardianWin(Isle isle) async {
  final b3 = SkyBoard.generate(4, 3);
  final c = await b83.onIsland(
      isle: isle,
      climb: SkyClimb(slot: b83.slotNowAm(), seed: 4, floor: 3, wind: 1, opened: [b3.entrance, b3.goal], hero: b3.goal, shards: 3));
  final t = (await c.startGuardianTurn())!;
  t.foeHp = 0;
  return c.finishGuardianTurn(t);
}

/// 숨은 보스(발드린 바람의 굴) 쓰러뜨리기
Future<Act3FightResult> winDen(AppController c) async {
  final b = c.startEncounter(c.denFight)!;
  b.foeHp = 0;
  while (!b.isOver) {
    b.tick();
    b.foeHp = 0;
  }
  return c.finishAct3Fight(b);
}

/// 입은 장비 [worn] 개 + 가방 장비 [bag] 개
Future<AppController> gearAccount({int worn = 3, int bag = 2}) => startVillage(14, farewell: true, more: {
      'armory': Armory(
        items: [
          if (worn > 0) const EquipItem(uid: 'w', base: EquipBase.dagger, grade: EquipGrade.blue, enhance: 3),
          if (worn > 1) const EquipItem(uid: 'b', base: EquipBase.armor, grade: EquipGrade.green),
          if (worn > 2) const EquipItem(uid: 'h', base: EquipBase.cap, grade: EquipGrade.white),
          for (var i = 0; i < bag; i++)
            EquipItem(uid: 'x$i', base: i.isEven ? EquipBase.gloves : EquipBase.boots, grade: EquipGrade.white),
        ],
        equipped: {
          if (worn > 0) EquipSlot.weapon: 'w',
          if (worn > 1) EquipSlot.body: 'b',
          if (worn > 2) EquipSlot.head: 'h',
        },
        crafts: 5,
        nextId: 20,
      ).toJson(),
    });

/// 가마솥 1이 [ready] 면 다 끓음, 아니면 끓는 중 (null 이면 빈 솥)
Future<AppController> benchAccount({bool? ready}) => startVillage(14, more: {
      'alchemy': {
        'discovered': ['healSmall', 'heal', 'manaSmall'],
        'cauldrons': 2,
        'brews': {
          if (ready != null)
            '0': {
              'put': ['herb', 'herb', 'slimeJelly'],
              'startedAt': vt0.subtract(const Duration(minutes: 10)).toIso8601String(),
              'readyAt': (ready ? vt0.subtract(const Duration(minutes: 1)) : vt0.add(const Duration(minutes: 5)))
                  .toIso8601String(),
            },
        },
      },
    }, gains: {
      MaterialId.herb.name: 6,
      MaterialId.slimeJelly.name: 4,
      'gold': 2000,
    });

/// 원정 [n] 마리 (돌아오는 중 · 남은 [minutes]분 · HP를 잃음)
Future<AppController> expAccount({int n = 1, int minutes = 9, int mana = 5, bool ads = true}) async {
  var c = await startVillage(14, farewell: true, gains: {'manaStone': mana});
  final now = b56.now;
  await (c.store as InMemoryRecordStore).saveVitals(Vitals(expeditions: [
    for (var i = 0; i < n; i++)
      Expedition(
        spawnId: 'x$i',
        monster: MonsterId.giantRat.name,
        lat: 37.5 + i * 0.001,
        lng: 127.0,
        distanceM: 300.0 + i * 100,
        mpCost: 6,
        startedAt: now.subtract(const Duration(minutes: 20)),
        arriveAt: now.subtract(const Duration(minutes: 8)),
        returnAt: now.add(Duration(minutes: minutes + i * 4)),
        petName: ['드레이크', '부엉'][i % 2],
        cleared: true,
        hpLost: 786,
        back: false,
      ),
  ]));
  c = (await b56.start(login: false, store: c.store as dynamic)).$1;
  if (ads) c.watchAd = (_) async => true;
  return c;
}

void main() {
  setUp(() => b56.now = b52.t0);

  group('#474 보석 길', () {
    test('하이랜드 수호자: 그 섬 속성 보석 2개 (섬 → 속성 표)', () async {
      expect({for (final i in HighlandRules.isles) i.id: PetEvoRules.guardianGemElement(i.id)}, {
        Isle.wind: Element.wind,
        Isle.thunder: Element.thunder,
        Isle.light: Element.light,
        Isle.ice: Element.ice,
        Isle.water: Element.water,
      });
      final r = await guardianWin(Isle.wind);
      expect(r.mats[MaterialId.gemWind], PetEvoRules.guardianGems);
      final others = [
        for (final e in Element.values)
          if (e != Element.wind) r.mats[Materials.elementGem(e)] ?? 0
      ].fold<int>(0, (a, b) => a + b);
      expect(others, 0);
    });

    test('숨은 보스: 독 보석 처음 3개 · 다시 1~2개 (진화의 돌과 따로)', () async {
      final c = await t93.atLamp();
      final r = await winDen(c);
      final gem = Materials.elementGem(Element.poison);
      expect(c.player.materialExact(gem), PetEvoRules.denGemFirst);
      expect(r.lines, contains('${Materials.info(gem).name} 3개를 얻었어요'));
      expect(r.lines, contains('진화의 돌을 얻었어요'));
      final r2 = await winDen(c);
      final got = c.player.materialExact(gem) - PetEvoRules.denGemFirst;
      expect(got, inInclusiveRange(PetEvoRules.denGemMin, PetEvoRules.denGemMax));
      expect(r2.lines, contains('${Materials.info(gem).name} $got개를 얻었어요'));
    });

    test('진화 창 얻는 곳 안내', () {
      expect(PetEvoRules.gemSources(Element.thunder), '하이랜드 뇌운 봉우리 수호자 · 보석 광맥');
      expect(PetEvoRules.gemSources(Element.poison), '3막 숨은 보스 · 보석 광맥');
      expect(PetEvoRules.gemSources(Element.light), '3막 발드린 등불 보스 · 하이랜드 햇살 정원 수호자 · 보석 광맥');
      expect(PetEvoRules.gemSources(Element.metal), '3막 셀레니아 등불 보스 · 보석 광맥');
      expect(PetEvoRules.gemSources(null), '3막 등불 보스 · 3막 숨은 보스 · 하이랜드 수호자 · 보석 광맥');
      // 10속성 모두 얻는 길이 있음
      for (final e in Element.values) {
        expect(PetEvoRules.gemSources(e).split(' · ').length, greaterThanOrEqualTo(2), reason: e.name);
      }
    });
  });

  group('#471 전투 칸 번호', () {
    test('보이는 번호 ↔ 저장 순서', () {
      expect([for (var i = 0; i < 4; i++) slotLabel(true, i)], [3, 4, 1, 2]);
      expect([for (var i = 0; i < 2; i++) slotLabel(false, i)], [1, 2]);
    });

    testWidgets('각성 뒤: 왼쪽부터 칸 1 · 2 · 3 · 4 · 끼우면 알림도 같은 번호', (tester) async {
      _phone(tester);
      late AppController c;
      await tester.runAsync(() async => c = await startVillage(18, farewell: true, more: awakened()));
      await tester.pumpWidget(_app(SkillScreen(controller: c)));
      await tester.pump();
      final xs = <int, double>{};
      for (var n = 1; n <= 4; n++) {
        final f = find.descendant(of: find.byKey(const Key('battleBar')), matching: find.text('칸 $n'));
        expect(f, findsOneWidget, reason: '칸 $n');
        xs[n] = tester.getCenter(f).dx;
      }
      expect(xs[1]! < xs[2]! && xs[2]! < xs[3]! && xs[3]! < xs[4]!, isTrue);
      // 맨 왼쪽(저장 2)이 칸 1
      expect(find.descendant(of: find.byKey(const Key('skillSlot_2')), matching: find.text('칸 1')), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
    });
  });

  group('#472 팔기 · 장비', () {
    testWidgets('팔 수 있는 장비 먼저 · 입는 중은 줄 제목 아래 맨 뒤', (tester) async {
      _phone(tester);
      late AppController c;
      await tester.runAsync(() async => c = await gearAccount());
      await tester.pumpWidget(_app(ShopScreen(controller: c, sellGroup: SellGroup.equip)));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.descendant(of: find.byKey(const Key('sellGrid')), matching: find.byKey(const Key('sellRow_e:x0'))),
          findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('sellGridWorn')), matching: find.byKey(const Key('sellRow_e:w'))),
          findsOneWidget);
      expect(find.text('입는 중 · 팔 수 없어요'), findsOneWidget);
      expect(tester.getTopLeft(find.byKey(const Key('sellWornHeader'))).dy,
          greaterThan(tester.getTopLeft(find.byKey(const Key('sellRow_e:x0'))).dy));
      expect(find.byKey(const Key('sellNoneSellable')), findsNothing);
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('팔 수 있는 장비가 없으면 맨 위 한 줄', (tester) async {
      _phone(tester);
      late AppController c;
      await tester.runAsync(() async => c = await gearAccount(bag: 0));
      await tester.pumpWidget(_app(ShopScreen(controller: c, sellGroup: SellGroup.equip)));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const Key('sellNoneSellable')), findsOneWidget);
      expect(find.byKey(const Key('sellGrid')), findsNothing);
      expect(find.byKey(const Key('sellGridWorn')), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
    });
  });

  group('#470 피피의 노점', () {
    testWidgets('잡화상과 같은 2열 칸 · 누르면 개수 고르는 창', (tester) async {
      _phone(tester);
      late AppController c;
      await tester.runAsync(() async {
        final c0 = await b53.opened();
        await c0.store.saveJson('jobs', awakened()['jobs'] as Map<String, dynamic>);
        c = (await b52.start(c0.store as InMemoryRecordStore)).$1;
      });
      await tester.pumpWidget(_app(TownScreen(controller: c)));
      await tester.pump(const Duration(milliseconds: 300));
      final item = c.stallItems.first;
      final card = find.byKey(Key('stall_${item.name}'));
      await tester.scrollUntilVisible(card, 300, scrollable: find.byType(Scrollable).first);
      expect(tester.widget(card), isA<ShopItemCard>());
      expect(find.descendant(of: find.byKey(const Key('townStall')), matching: find.byType(EqualHeightRow)), findsWidgets);
      expect(find.descendant(of: find.byKey(const Key('townStall')), matching: find.byKey(Key('price_${item.name}'))),
          findsOneWidget);
      await tester.tap(card);
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byKey(const Key('buyCancel')), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
    });
  });

  group('#469 작업대', () {
    for (final (ready, key) in [(true, 'brewCollect_0'), (null, 'brewBoil_0'), (false, 'brewNextEmpty')]) {
      testWidgets('큰 버튼은 칸 아래 · 칸과 12 · 높이 44 ($key)', (tester) async {
        _phone(tester);
        late AppController c;
        await tester.runAsync(() async => c = await benchAccount(ready: ready));
        await tester.pumpWidget(_app(AlchemyScreen(controller: c)));
        await tester.pump(const Duration(milliseconds: 400));
        final slots = tester.getRect(find.byKey(const Key('brewSlots')).first);
        final btn = tester.getRect(find.byKey(Key(key)).first);
        expect(btn.top - slots.bottom, ready == null ? greaterThanOrEqualTo(12) : moreOrLessEquals(12, epsilon: 0.5));
        expect(btn.height, moreOrLessEquals(44, epsilon: 0.5));
        // 칸 줄 좌우 여백 16
        final page = tester.getRect(find.byKey(const Key('cauldronScroll_0')));
        expect(slots.left - page.left, moreOrLessEquals(16, epsilon: 0.5));
        expect(page.right - slots.right, moreOrLessEquals(16, epsilon: 0.5));
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 3));
      });
    }
  });

  group('#473 원정 「바로」', () {
    Future<void> strip(WidgetTester tester, AppController c, {bool open = false}) async {
      await tester.pumpWidget(_app(Scaffold(
          body: Align(
              alignment: Alignment.bottomCenter,
              child: ExpeditionStrip(controller: c, open: open, onToggle: () {}, onRush: (ex) => showRushSheet(tester.element(find.byType(Scaffold)), c, ex))))));
      await tester.pump(const Duration(milliseconds: 200));
    }

    testWidgets('한 마리: 띠에 「바로」 · 누르면 서두를까 창', (tester) async {
      _phone(tester);
      late AppController c;
      await tester.runAsync(() async => c = await expAccount());
      await strip(tester, c);
      expect(find.byKey(const Key('expRush_x0')), findsOneWidget);
      expect(find.byKey(const Key('expRushDim_x0')), findsNothing);
      await tester.tap(find.byKey(const Key('expRush_x0')));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byKey(const Key('rushSheet')), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('여러 마리: 카드마다 · 마석 0 + 광고 없음이면 흐리게 · 1분 미만이면 숨김', (tester) async {
      _phone(tester);
      late AppController c;
      await tester.runAsync(() async => c = await expAccount(n: 2, mana: 0, ads: false));
      await strip(tester, c, open: true);
      expect(find.byKey(const Key('expRush_x0')), findsOneWidget);
      expect(find.byKey(const Key('expRush_x1')), findsOneWidget);
      expect(find.byKey(const Key('expRushDim_x0')), findsOneWidget);
      late AppController s;
      await tester.runAsync(() async => s = await expAccount(minutes: 0));
      await strip(tester, s);
      expect(find.byKey(const Key('expRush_x0')), findsNothing);
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('SE: HP 줄은 아래로', (tester) async {
      _phone(tester, w: 375);
      late AppController c;
      await tester.runAsync(() async => c = await expAccount(n: 2));
      await strip(tester, c, open: true);
      expect(find.byKey(const Key('expCardLoss_x0')), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
    });
  });
}
