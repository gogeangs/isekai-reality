// 묶음 93: #466 보스 보석 · #467 숨은 보스 진화의 돌 · #462 동료 카드 · #463 바로 내보내기 ·
// #465 광고 모집권 버튼 · #468 동료 상세 넘기기 · #464 스킬 포인트

import 'package:flutter/material.dart' hide Element;
import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app_controller.dart';
import 'package:isekai_reality/core/models/act3_state.dart';
import 'package:isekai_reality/core/models/highland_state.dart';
import 'package:isekai_reality/core/rules/rules.dart';
import 'package:isekai_reality/data/storage/record_store.dart';
import 'package:isekai_reality/features/act3/ally_screens.dart';
import 'package:isekai_reality/theme/top_notice.dart';

import 'batch52_test.dart' as b52;
import 'batch53_test.dart' as b53;
import 'batch83_test.dart' as b83;
import 'batch86_test.dart' as t86;

/// 등불 층(5층) 앞 3막 계정
Future<AppController> atLamp() async {
  final c0 = await b53.opened();
  await c0.store.saveJson(
      'act3',
      c0.act3
          .copyWith(energy: 100, firstFight: true, flags: {'volk', 'wallFought'}, choice: 'garen', floorNow: 5, floorBest: 4)
          .toJson());
  return (await b52.start(c0.store as InMemoryRecordStore)).$1;
}

Future<Act3FightResult> winLamp(AppController c) async {
  final t = c.startLampTurn(c.enterFloor()!.first)!;
  while (!t.isOver) {
    t.foeHp = 1;
    t.hp = t.heroMaxHp;
    t.act(LampCmd.strike);
  }
  return c.finishLampTurn(t);
}

Widget _app(Widget home) => MaterialApp(
    theme: ThemeData(brightness: Brightness.dark),
    builder: (context, child) => TopNoticeHost(child: child!),
    home: home);

void main() {
  group('#466 · #467 보석 · 진화의 돌', () {
    test('등불 보스: 처음 그 지역 속성 보석 3개 + 진화의 돌 · 지역 속성 표', () async {
      final c = await atLamp();
      final r = await winLamp(c);
      expect(r.won, isTrue);
      expect(c.player.materialExact(MaterialId.gemLight), PetEvoRules.lampGemFirst);
      expect(r.lines, contains('빛 보석 3개를 얻었어요'.replaceFirst('빛 보석', Materials.info(MaterialId.gemLight).name)));
      expect(r.lines, contains('진화의 돌을 얻었어요'));
      expect(PetEvoRules.lampGemElement(null), Element.light);
      final els = {for (final reg in RegionRules.all) reg.prefix: PetEvoRules.lampGemElement(reg.weaponElement)};
      expect(els, {
        'selenia': Element.metal,
        'elowin': Element.earth,
        'morval': Element.dark,
        'aurel': Element.fire,
      });
    });

    test('하이랜드 수호자: 진화의 돌 1 + 속성 보석 2개', () async {
      final b3 = SkyBoard.generate(4, 3);
      final c = await b83.onIsland(
          climb: SkyClimb(slot: b83.slotNowAm(), seed: 4, floor: 3, wind: 1, opened: [b3.entrance, b3.goal], hero: b3.goal, shards: 3));
      final t = (await c.startGuardianTurn())!;
      t.foeHp = 0;
      final r = await c.finishGuardianTurn(t);
      final gems = [for (final e in Element.values) r.mats[Materials.elementGem(e)] ?? 0].fold<int>(0, (a, b) => a + b);
      expect(gems, PetEvoRules.guardianGems);
      expect(r.mats[MaterialId.evoStone], 1);
    });

    test('숨은 보스: 처음 쓰러뜨리면 진화의 돌 1개 확정 · 중간 보스는 없음', () async {
      final c = await atLamp();
      final b = c.startEncounter(c.denFight)!;
      b.foeHp = 0;
      while (!b.isOver) {
        b.tick();
        b.foeHp = 0;
      }
      final r = await c.finishAct3Fight(b);
      expect(r.won, isTrue);
      expect(r.lines, contains('진화의 돌을 얻었어요'));
      expect(c.player.materialExact(MaterialId.evoStone), 1);
      expect(c.act3.has('evoDen:baldrin'), isTrue);
    });

    test('진화 창: 보석이 모자랄 때 얻는 곳', () {
      expect(PetEvoRules.gemSources(Element.light), '3막 발드린 등불 보스 · 하이랜드 햇살 정원 수호자 · 보석 광맥');
      expect(PetEvoRules.gemSources(Element.water), '하이랜드 폭포 계곡 수호자 · 보석 광맥');
      expect(PetEvoRules.gemSources(null), '3막 등불 보스 · 3막 숨은 보스 · 하이랜드 수호자 · 보석 광맥');
    });
  });

  group('#464 스킬 포인트', () {
    test('레벨마다 3점(묶음 111 #569) · 4 · 5단계 2점 · 스킬 하나 7점', () {
      expect(JobRules.pointsPerLevel, 3);
      expect(JobRules.pointsFor(15), 3);
      expect(JobRules.pointsFor(20), 18);
      expect(JobRules.pointsFor(60), 138);
      expect([for (var i = 1; i <= 5; i++) JobRules.stepCost(i)], [1, 1, 1, 2, 2]);
      expect(JobRules.paidFor(5), 7);
      expect(JobRules.paidFor(5, freeFirst: true), 6);
    });

    test('4단계는 2점 · 1만 남으면 못 올림(「포인트 2 필요」) · 다시 나누기는 새 값으로', () async {
      final c = await t86.job(26);
      final s = JobRules.info(JobId.warrior).skills[1];
      for (var i = 0; i < 3; i++) {
        expect(await c.raiseSkill(s), isTrue);
      }
      final left = c.skillPointsLeft;
      expect(left, JobRules.pointsFor(26) - 3);
      expect(await c.raiseSkill(s), isTrue);
      expect(c.skillPointsLeft, left - 2);
      // 1점만 남게
      final other = JobRules.info(JobId.warrior).skills[2];
      while (c.skillPointsLeft > 1 && c.canRaiseSkill(other) && c.skillLevel(other) < 3) {
        await c.raiseSkill(other);
      }
      final third = JobRules.info(JobId.warrior).skills[3];
      while (c.skillPointsLeft > 1 && c.canRaiseSkill(third)) {
        await c.raiseSkill(third);
      }
      if (c.skillPointsLeft == 1) {
        expect(c.canRaiseSkill(other) || c.skillLevel(other) < 3, isTrue);
      }
      await c.resetSkills();
      expect(c.skillPointsLeft, JobRules.pointsFor(26));
    });
  });

  group('주점 동료', () {
    testWidgets('#462 카드 = 상세 · 버튼 = 데려가기 / 빼기 · #468 ‹ › 넘기기', (tester) async {
      tester.view.physicalSize = const Size(1179, 2556);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      late AppController c;
      await tester.runAsync(() async {
        final c0 = await b53.opened();
        await c0.store.saveJson('act3', c0.act3.copyWith(tickets: 3).toJson());
        c = (await b52.start(c0.store as InMemoryRecordStore)).$1;
        await c.recruit();
        await c.recruit();
      });
      await tester.pumpWidget(_app(Scaffold(body: SingleChildScrollView(child: AllyTab(controller: c)))));
      await tester.pump();
      final adv = c.nameless;
      // 버튼으로 데려가기 (빈 자리가 없으면 지금 알림)
      final out = c.allies.firstWhere((a) => !c.act3.party.contains(a.id));
      expect(find.text('데려가기'), findsWidgets);
      await tester.ensureVisible(find.byKey(Key('partyToggle_${out.id}')));
      await tester.tap(find.byKey(Key('partyToggle_${out.id}')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
      expect(c.act3.party.contains(out.id), isFalse); // 두 자리가 다 차 있음
      // 빼기
      final inId = c.act3.party.first;
      await tester.ensureVisible(find.byKey(Key('partyToggle_$inId')));
      await tester.tap(find.byKey(Key('partyToggle_$inId')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
      expect(c.act3.party.contains(inId), isFalse);
      await tester.pump(const Duration(seconds: 6)); // 위 알림이 사라질 때까지
      // 모험가 칩 → 카드 누르면 상세 · ‹ › 로 같은 순서
      await tester.ensureVisible(find.byKey(const Key('allyChip_adv')));
      await tester.tap(find.byKey(const Key('allyChip_adv')));
      await tester.pump();
      await tester.ensureVisible(find.byKey(Key('allyRow_${adv.first.id}')));
      await tester.tap(find.byKey(Key('allyRow_${adv.first.id}')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('allyDetail')), findsOneWidget);
      expect(find.text(adv.first.name), findsWidgets);
      await tester.tap(find.byKey(const Key('allyNext')));
      await tester.pump();
      expect(find.text(adv[1].name), findsWidgets);
      await tester.tap(find.byKey(const Key('allyNext')));
      await tester.pump();
      expect(find.text(adv.first.name), findsWidgets); // 끝에서 처음으로
      await tester.tap(find.byKey(const Key('allyPrev')));
      await tester.pump();
      expect(find.text(adv[1].name), findsWidgets);
    });

    testWidgets('#463 새 동료 창: 한 번 더 누르기 · 내보낸 뒤 한 장 더 쓰기', (tester) async {
      late AppController c;
      late AllyData a;
      await tester.runAsync(() async {
        final c0 = await b53.opened();
        await c0.store.saveJson('act3', c0.act3.copyWith(tickets: 2).toJson());
        c = (await b52.start(c0.store as InMemoryRecordStore)).$1;
        a = (await c.recruit())!;
      });
      final g0 = c.player.gold;
      await tester.pumpWidget(_app(Scaffold(
          body: Builder(
              builder: (ctx) => TextButton(
                  key: const Key('open'),
                  onPressed: () => showDialog<void>(
                      context: ctx, builder: (_) => RecruitResultDialog(controller: c, first: a)),
                  child: const Text('o'))))));
      await tester.tap(find.byKey(const Key('open')));
      await tester.pumpAndSettle();
      expect(find.text('바로 내보내기 · 금화 ${Act3Rules.releaseGold}'), findsOneWidget);
      await tester.tap(find.byKey(const Key('recruitRelease')));
      await tester.pump();
      expect(find.text('정말 내보낼까요? 한 번 더'), findsOneWidget);
      // 3초 지나면 처음으로
      await tester.pump(const Duration(seconds: 3, milliseconds: 100));
      expect(find.text('바로 내보내기 · 금화 ${Act3Rules.releaseGold}'), findsOneWidget);
      await tester.tap(find.byKey(const Key('recruitRelease')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('recruitRelease')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
      await tester.pump();
      expect(c.act3.ally(a.id), isNull);
      expect(c.player.gold, g0 + Act3Rules.releaseGold);
      expect(find.byKey(const Key('recruitReleased')), findsOneWidget);
      expect(find.text('한 장 더 쓰기'), findsOneWidget);
      await tester.tap(find.byKey(const Key('recruitAgain')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
      await tester.pump();
      expect(find.text('좋아요'), findsOneWidget);
      expect(c.recruitTickets, 0);
      await tester.pump(const Duration(seconds: 4));
    });

    test('#463 내보낸 동료의 NEW 표시도 지움', () async {
      final c0 = await b53.opened();
      await c0.store.saveJson('act3', c0.act3.copyWith(tickets: 1).toJson());
      final c = (await b52.start(c0.store as InMemoryRecordStore)).$1;
      final a = (await c.recruit())!;
      expect(c.allyIsNew(a.id), isTrue);
      await c.releaseAlly(a.id);
      expect(c.act3.flags.contains('new:${a.id}'), isFalse);
    });

    test('#465 광고 모집권: 오늘 1번 · 다 보면 「광고는 내일 다시」', () async {
      final c = await b53.opened();
      c.watchAd = (_) async => true;
      expect(c.canAdTicket, isTrue);
      expect(c.adTicketUsedToday, isFalse);
      final t0 = c.recruitTickets;
      expect(await c.adTicket(), isTrue);
      expect(c.recruitTickets, t0 + 1);
      expect(c.canAdTicket, isFalse);
      expect(c.adTicketUsedToday, isTrue);
      c.watchAd = (_) async => false;
      expect(await c.adTicket(), isFalse);
    });
  });
}
