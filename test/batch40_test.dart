// 묶음 40: 대장간 화면 다시 (#220~#223) — 묶음 114 #593 에서 첫 화면 + 기능 화면으로 바뀌어 맞춰 고침

import 'package:flutter/material.dart' hide Element;
import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app_controller.dart';
import 'package:isekai_reality/core/models/armory.dart';
import 'package:isekai_reality/core/rules/rules.dart';
import 'package:isekai_reality/features/smithy/smithy_screen.dart';
import 'package:isekai_reality/theme/ornaments.dart';

import 'support/smithy_seed.dart';

void phone(WidgetTester tester,
    {Size size = const Size(750, 1334), double dpr = 2, double text = 1}) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = dpr;
  tester.platformDispatcher.textScaleFactorTestValue = text;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

String allText(WidgetTester tester) => [
      for (final w in tester.widgetList<Text>(find.byType(Text)))
        w.data ?? w.textSpan?.toPlainText() ?? '',
      for (final w in tester.widgetList<KText>(find.byType(KText))) w.data,
    ].join('\n').replaceAll('\u2060', '');

void main() {
  Future<AppController> open(WidgetTester tester,
      {int gold = 5000, int stones = 1, Map<String, int>? mats, SmithyFn? fn}) async {
    late AppController c;
    await tester.runAsync(() async => c = mats == null
        ? await startSmithy(gold: gold, stones: stones)
        : await startSmithy(gold: gold, stones: stones, mats: mats));
    await tester.pumpWidget(MaterialApp(
        home: fn == null ? SmithyScreen(controller: c) : SmithyFnScreen(controller: c, fn: fn)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    return c;
  }

  group('#220 → #593 첫 화면 · 기능 화면', () {
    testWidgets('첫 화면: 탭 없음 · 마석 · 금화 · 여섯 칸 + 분해', (tester) async {
      phone(tester, text: 1.12);
      await open(tester);
      expect(find.byKey(const Key('smithyTab_0')), findsNothing);
      expect(find.byKey(const Key('sceneMana')), findsOneWidget);
      expect(find.byKey(const Key('sceneGold')), findsOneWidget);
      for (final fn in SmithyFn.values) {
        expect(find.byKey(Key('smithyCell_${fn.name}')), findsOneWidget);
      }
      expect(find.text('재료 가공'), findsNothing);
      expect(find.text('가공'), findsOneWidget);
      await tester.pump(const Duration(seconds: 9));
    });

    testWidgets('제작 화면: 내려도 위쪽이 그대로 · 첫 장비 카드가 첫 화면에', (tester) async {
      phone(tester, text: 1.12);
      await open(tester, fn: SmithyFn.craft);
      final top = tester.getRect(find.byKey(const Key('smithyHeader'))).bottom;
      final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
      final first = find.byWidgetPredicate(
          (w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('recipe_'));
      expect(tester.getRect(first.first).top, lessThan(screen.height - 40));
      await tester.drag(find.byKey(const Key('smithyList')), const Offset(0, -600));
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.getRect(find.byKey(const Key('smithyHeader'))).bottom, top);
      await tester.pump(const Duration(seconds: 9));
    });

    test('도르군 안내 말 (첫 화면 말풍선은 지금 말 그대로)', () {
      expect(VillageRules.smithyGuide(2), '닳은 건 고쳐 써라. 안 쓰는 건 분해하면 재료로 돌려주지.');
      expect(VillageRules.smithyGuide(1), contains('부서지지'));
    });

    testWidgets('가공 화면엔 가공만, 채집 도구 수리는 수리 화면 아래', (tester) async {
      phone(tester);
      await open(tester, fn: SmithyFn.process);
      expect(allText(tester), isNot(contains('채집 도구')));
      await open(tester, fn: SmithyFn.repair);
      await tester.drag(find.byKey(const Key('smithyList')), const Offset(0, -3000));
      await tester.pump(const Duration(milliseconds: 500));
      expect(allText(tester), contains('채집 도구'));
      await tester.pump(const Duration(seconds: 9));
    });
  });

  group('#221 → #593 제작', () {
    test('비교 한 줄: 좋아지면 ▲, 나빠지면 ▼, 숫자는 실제 값', () {
      const worn = EquipItem(uid: 'x', base: EquipBase.dagger, grade: EquipGrade.white);
      expect(EquipmentRules.compareWith(EquipBase.dagger, worn), isEmpty);
      const strong = EquipItem(uid: 'y', base: EquipBase.dagger, grade: EquipGrade.green, enhance: 2);
      final lines = EquipmentRules.compareWith(EquipBase.dagger, strong);
      expect(lines.first.$1, isFalse);
      expect(lines.first.$2, startsWith('공격 -'));
      const weak = EquipItem(uid: 'z', base: EquipBase.staff, grade: EquipGrade.white);
      expect(EquipmentRules.compareWith(EquipBase.ironSword, weak), isNotEmpty);
    });

    testWidgets('부위 칩 · 만들 수 있는 장비가 위 · 새 부위 · 「만들 수 있어요」 표지 없음', (tester) async {
      // 목록 전체가 한 화면에 그려지게 아주 긴 화면
      phone(tester, size: const Size(1290, 12000), dpr: 3);
      final c = await open(tester, fn: SmithyFn.craft);
      expect(find.byKey(const Key('slotChip_all')), findsOneWidget);
      expect(find.byKey(const Key('canMake_cap')), findsNothing);
      await tester.tap(find.byKey(const Key('slotChip_body')));
      await tester.pump();
      expect(find.byKey(const Key('recipe_armor')), findsOneWidget);
      expect(find.byKey(const Key('recipe_cap')), findsNothing);
      await tester.tap(find.byKey(const Key('slotChip_hands')));
      await tester.pump();
      expect(find.text('새 부위'), findsWidgets);
      await tester.tap(find.byKey(const Key('slotChip_all')));
      await tester.pump();
      final lv = c.player.level.level;
      final ready = [for (final i in EquipmentRules.all) if (EquipmentRules.shownAt(i.id, lv) && c.canCraft(i.id) == CraftCheck.ok) i.id.name];
      final notReady = [
        for (final i in EquipmentRules.all)
          if (EquipmentRules.shownAt(i.id, lv) &&
              (c.canCraft(i.id) == CraftCheck.materials || c.canCraft(i.id) == CraftCheck.manaStones))
            i.id.name
      ];
      expect(ready, isNotEmpty);
      expect(notReady, isNotEmpty);
      double y(String n) => tester.getTopLeft(find.byKey(Key('recipe_$n'), skipOffstage: false)).dy;
      final yReady = ready.map(y).reduce((a, b) => a > b ? a : b);
      final yRest = notReady.map(y).reduce((a, b) => a < b ? a : b);
      expect(yReady, lessThan(yRest));
      await tester.pump(const Duration(seconds: 9));
    });

    testWidgets('확인 창: 귀한 재료를 고르면 색 점과 한 줄', (tester) async {
      phone(tester, size: const Size(1290, 2796), dpr: 3);
      final c = await open(tester, fn: SmithyFn.craft);
      final crafts = c.armory.crafts;
      await tester.tap(find.byKey(const Key('craft_cap')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('craftSheet')), findsOneWidget);
      expect(find.byKey(const Key('rare_none')), findsOneWidget);
      expect(find.byKey(const Key('gradeDots')), findsOneWidget);
      expect(find.byKey(const Key('craftCompare')), findsOneWidget);
      await tester.tap(find.byKey(const Key('rare_glossyFur')));
      await tester.pump();
      expect(find.byKey(const Key('rareHint')), findsOneWidget);
      expect(allText(tester), isNot(contains('확률')));
      await tester.tap(find.byKey(const Key('craftCancel')));
      await tester.pumpAndSettle();
      expect(c.armory.crafts, crafts);
      await tester.tap(find.byKey(const Key('craft_cap')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('craftConfirm')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pumpAndSettle();
      expect(c.armory.crafts, crafts + 1);
      expect(find.byKey(const Key('equipNow')), findsOneWidget);
      await tester.pump(const Duration(seconds: 9));
    });

    testWidgets('귀한 재료가 없으면 넣기 칸 없이 짧은 확인 창', (tester) async {
      phone(tester, size: const Size(1290, 2796), dpr: 3);
      await open(tester, mats: const {'ratHide': 4}, fn: SmithyFn.craft);
      await tester.tap(find.byKey(const Key('craft_cap')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('craftSheet')), findsOneWidget);
      expect(find.byKey(const Key('rare_none')), findsNothing);
      expect(find.byKey(const Key('craftConfirm')), findsOneWidget);
      await tester.pump(const Duration(seconds: 9));
    });
  });

  group('#222 → #593 강화 · 수리', () {
    testWidgets('입는 중이 위 · 가방 아래 · 드는 것', (tester) async {
      phone(tester, size: const Size(1290, 2796), dpr: 3);
      await open(tester, stones: 0, fn: SmithyFn.enhance);
      expect(find.byKey(const Key('group_worn')), findsOneWidget);
      await tester.scrollUntilVisible(find.byKey(const Key('group_bag')), 300,
          scrollable: find.descendant(of: find.byKey(const Key('smithyList')), matching: find.byType(Scrollable)));
      expect(find.byKey(const Key('group_bag')), findsOneWidget);
      expect(find.byKey(const Key('enhanceCost_w'), skipOffstage: false), findsOneWidget);
      await tester.pump(const Duration(seconds: 9));
    });

    testWidgets('모두 수리 · 닳은 것만 · 분해 메뉴 없음', (tester) async {
      phone(tester, size: const Size(1290, 2796), dpr: 3);
      final c = await open(tester, fn: SmithyFn.repair);
      final total = c.masteryRepairCost(c.armory.byUid('w')!) + c.masteryRepairCost(c.armory.byUid('b')!);
      expect(find.text('모두 수리 · 금화 $total'), findsOneWidget);
      expect(find.byKey(const Key('more_w')), findsNothing);
      expect(find.byKey(const Key('repairCard_f'), skipOffstage: false), findsOneWidget);
      await tester.tap(find.byKey(const Key('repairAll')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
      await tester.pumpAndSettle();
      expect(c.armory.byUid('w')!.durability, EquipmentRules.maxDurability);
      expect(c.armory.byUid('b')!.durability, EquipmentRules.maxDurability);
      expect(c.armory.byUid('f')!.durability, 20); // 가방 장비는 그대로
      expect(find.text('모두 멀쩡해요'), findsOneWidget);
      await tester.pump(const Duration(seconds: 9));
    });

    testWidgets('금화가 모자라면 모두 수리가 꺼지고 모자란 금화', (tester) async {
      phone(tester, size: const Size(1290, 2796), dpr: 3);
      final c = await open(tester, gold: 3, fn: SmithyFn.repair);
      final total = c.masteryRepairCost(c.armory.byUid('w')!) + c.masteryRepairCost(c.armory.byUid('b')!);
      expect(allText(tester), contains('금화 ${total - 3} 모자라요'));
      await tester.pump(const Duration(seconds: 9));
    });
  });

  group('#223 → #593 속성', () {
    testWidgets('있는 장비: 창의 큰 단추 셋 · 없는 장비: 속성 고르기 · 입히기', (tester) async {
      phone(tester, size: const Size(1290, 2796), dpr: 3);
      final c = await open(tester, fn: SmithyFn.element);
      expect(find.byKey(const Key('elementOf_w')), findsOneWidget);
      expect(find.byKey(const Key('elementNone_h')), findsOneWidget);
      await tester.tap(find.byKey(const Key('elementBtn_w')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('elementIntro')), findsOneWidget);
      expect(find.byKey(const Key('smith_upgrade_w')), findsOneWidget);
      expect(find.byKey(const Key('smith_change_w')), findsOneWidget);
      expect(find.byKey(const Key('smith_extract_w')), findsOneWidget);
      expect(allText(tester), isNot(contains('25%')));
      expect(allText(tester), isNot(contains('확률')));
      await tester.tap(find.byKey(const Key('smith_change_w')));
      await tester.pump();
      expect(find.byKey(const Key('pick_change_w_water')), findsOneWidget);
      Navigator.of(tester.element(find.byKey(const Key('elementSheet')))).pop();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('elementBtn_h')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('pick_apply_h_water')));
      await tester.pump();
      final gold = c.player.gold;
      await tester.tap(find.byKey(const Key('smith_apply_h')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
      await tester.pumpAndSettle();
      expect(c.player.gold, gold - SmithRules.gold(SmithAction.apply));
      await tester.pump(const Duration(seconds: 9));
    });
  });

  test('예전 기록(#124): 입은 장비·속성·강화·내구도 그대로', () async {
    final c = await startSmithy();
    final w = c.armory.byUid('w')!;
    expect(c.armory.isWorn(w), isTrue);
    expect(w.element, Element.fire);
    expect(w.elementLevel, 1);
    expect(w.enhance, 2);
    expect(w.durability, 40);
    expect(c.armory.byUid('f')!.durability, 20);
  });
}
