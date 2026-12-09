// 묶음 91: #452 누르기 1/40 · #453 동료 「새로 옴」 · #454 가방은 칸을 넘지 않음 · #455 마레 「팔까요?」 ·
// #456 아기 드레이크 그림 · #457 여관 광고 문구 · #458 하이랜드 이어하기

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app_controller.dart';
import 'package:isekai_reality/core/models/bag_state.dart';
import 'package:isekai_reality/core/models/daily_record.dart';
import 'package:isekai_reality/core/models/highland_state.dart';
import 'package:isekai_reality/core/models/pet_state.dart';
import 'package:isekai_reality/core/rules/rules.dart';
import 'package:isekai_reality/features/pets/mare_find.dart';
import 'package:isekai_reality/theme/ornaments.dart';

import 'batch53_test.dart' as b53;
import 'batch72_test.dart' as b72;
import 'batch83_test.dart' as b83;
import 'support/village_seed.dart';

/// 가방이 꼭 가득 (재료 한 칸씩, 장비 둘 안 입음)
Future<AppController> full({Map<String, dynamic>? more, DateTime Function()? clock}) async {
  var c = await startVillage(12, more: more, clock: clock);
  final fill = [for (final m in MaterialId.values) if (c.player.materialExact(m) == 0) m]
      .take(c.bagCapacity - c.bagUsed);
  c = await startVillage(12, more: more, clock: clock, gains: {for (final m in fill) m.name: 1});
  return c;
}

void main() {
  group('#454 가방은 어떤 경우에도 칸을 넘지 않음', () {
    test('가방 넣기 함수를 거치지 않은 길로 얻어도 일이 끝나면 넘친 만큼 우편함으로 · 최근 것부터', () async {
      final c = await full();
      expect(c.bagUsed, c.bagCapacity);
      final fresh = [for (final m in MaterialId.values) if (c.player.materialExact(m) == 0) m].take(3).toList();
      await c.gainRawForTest({for (final m in fresh) m.name: 2});
      expect(c.bagUsed, lessThanOrEqualTo(c.bagCapacity));
      // 새로 얻은 세 가지가 그대로 우편함에 (예전 것은 그대로)
      final m = c.giftMails.firstWhere((m) => m.id.startsWith('bag_'));
      expect(m.gifts, {for (final x in fresh) x.name: 2});
      expect(m.expiresAt, isNull);
      expect(c.takeBagMailed(), 3);
      expect(c.takeBagShrunk(), 0);
    });

    test('같은 재료 칸이 99를 넘어 새 칸이 필요하면 넘는 만큼만', () async {
      final c = await full();
      final have = [for (final m in MaterialId.values) if (c.player.materialExact(m) == 1) m].first;
      await c.gainRawForTest({have.name: 120}); // 1 + 120 = 121 → 2칸
      expect(c.bagUsed, c.bagCapacity);
      // 새로 넘친 칸(가장 최근)은 그 재료의 남는 몫 22개
      expect(c.player.materialExact(have), 99);
      expect(c.giftMails.firstWhere((m) => m.id.startsWith('bag_')).gifts, {have.name: 22});
    });

    test('필드 사냥 · 알 · 가방이 가득할 때 모든 길에서 넣은 뒤 칸 ≤ 가방', () async {
      final c = await b72.fullBag();
      for (var i = 0; i < 3; i++) {
        final spawn = c.todaySpawns[i];
        final b = c.startFieldBattle(spawn)!..runToEnd();
        await c.finishFieldBattle(spawn, b);
        expect(c.bagUsed, lessThanOrEqualTo(c.bagCapacity));
      }
      await c.admitBagForTest(const {'egg:rare': 1, 'alc:healBig': 2, 'pouch': 1, 'herb': 3});
      expect(c.bagUsed, lessThanOrEqualTo(c.bagCapacity));
    });

    test('큰 짐 보따리가 끝난 다음 날: 넘친 만큼 최근 것부터 우편함으로 · 「가방 칸이 줄어」', () async {
      var now = vt0;
      final day = int.parse(DailyRecord.dayKeyOf(vt0).replaceAll('-', ''));
      final c = await full(clock: () => now, more: {
        'jobs': {
          'marks': {'bigPackDay': day},
        },
      });
      final cap = c.bagCapacity;
      expect(c.bagUsed, cap);
      now = vt0.add(const Duration(days: 1));
      await c.settleBag();
      expect(c.bagCapacity, lessThan(cap));
      expect(c.bagUsed, c.bagCapacity);
      final m = c.giftMails.firstWhere((m) => m.id.startsWith('bag_'));
      expect(m.title, '가방 칸이 줄어 맡아 둔 것');
      expect(c.takeBagShrunk(), cap - c.bagCapacity);
      expect(c.takeBagMailed(), 0);
    });

    test('켤 때 한 번: 칸보다 많은 기록 · 예전 창에 맡겨 둔 것 → 우편함', () async {
      final c = await startVillage(12, gains: {for (final m in MaterialId.values.take(60)) m.name: 1}, more: {
        'bag': const BagState(hold: {'herb': 4, 'item:healSmall': 1}).toJson(),
      });
      expect(c.bagUsed, lessThanOrEqualTo(c.bagCapacity));
      expect(c.giftMails.any((m) => m.gifts['item:healSmall'] == 1), isTrue);
      expect(c.pendingBagShrunk, greaterThan(0));
    });

    test('걸음 주머니는 가방 대신 우편으로 (#567)', () async {
      final c = await startVillage(12);
      await c.admitBagForTest(const {'pouch': 2});
      expect(c.gather.pouches, 0);
      expect(c.mail.mails.any((m) => m.gifts['pouch'] == 2), isTrue);
    });
  });

  group('#455 마레가 주워 온 것', () {
    Future<AppController> withFind({bool fullBag = false}) async {
      final more = {
        'pets': PetState(
          pets: [Pet(uid: 'p1', species: PetSpecies.leviathan, name: '마레', bornAt: DateTime(2026, 11, 1))],
          companion: 'p1',
          firstPet: 'p1',
          farewellAt: DateTime(2026, 11, 2),
          mareFinds: const {'riverPearl': 2},
        ).toJson(),
      };
      return fullBag ? full(more: more) : startVillage(12, more: more);
    }

    test('창 내용 · 가방에 넣기', () async {
      final c = await withFind();
      final rare = HarvestRules.info(HarvestKind.water).rare;
      expect(rare, MaterialId.riverPearl);
      final x = c.mareFind!;
      expect(x.count, 2);
      expect(x.name, '마레');
      expect(x.fits, isTrue);
      expect(x.gold, 2 * BagRules.materialPrice(MaterialId.riverPearl));
      await c.keepMareFind();
      expect(c.mareFind, isNull);
      expect(c.player.materialExact(MaterialId.riverPearl), 2);
    });

    test('팔기 → 잡화상에 파는 값', () async {
      final c = await withFind();
      final g0 = c.player.gold;
      final got = await c.sellMareFind();
      expect(got, 2 * BagRules.materialPrice(MaterialId.riverPearl));
      expect(c.player.gold, g0 + got);
      expect(c.player.materialExact(MaterialId.riverPearl), 0);
      expect(c.mareFind, isNull);
    });

    test('가방이 가득하면 「우편함에 맡기기」 · 넣으면 우편함', () async {
      final c = await withFind(fullBag: true);
      expect(c.mareFind!.fits, isFalse);
      await c.keepMareFind();
      expect(c.giftMails.any((m) => m.gifts['riverPearl'] == 2), isTrue);
      expect(c.bagUsed, lessThanOrEqualTo(c.bagCapacity));
    });

    testWidgets('창: 문구 · 버튼 · 닫으면 가방에 넣기와 같음', (tester) async {
      late AppController c;
      await tester.runAsync(() async => c = await withFind());
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: Builder(
                  builder: (ctx) => TextButton(
                      key: const Key('open'), onPressed: () => showMareFindDialog(ctx, c), child: const Text('열기'))))));
      await tester.tap(find.byKey(const Key('open')));
      await tester.pumpAndSettle();
      expect(tester.widget<KText>(find.byKey(const Key('mareFindText'))).data,
          '물가에서 ${Materials.info(MaterialId.riverPearl).name} 2개를 주워 왔어요');
      expect(find.textContaining('가방에 넣기', findRichText: true), findsOneWidget);
      expect(find.textContaining('팔기 · 금화 ', findRichText: true), findsOneWidget);
      await tester.tap(find.byKey(const Key('mareKeep')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pumpAndSettle();
      expect(c.mareFind, isNull);
      expect(c.player.materialExact(MaterialId.riverPearl), 2);
    });
  });

  group('#458 하이랜드 이어하기', () {
    test('깃털 하나로 이어함: 같은 층 · 걷은 칸 그대로 · 바람 = 그 층 바람', () async {
      final b2 = SkyBoard.generate(5, 2);
      final c = await b83.onIsland(
          mats: const {'skyFeather': 2},
          climb: SkyClimb(slot: b83.slotNowAm(), seed: 5, floor: 2, wind: 0, opened: [b2.entrance], hero: b2.entrance));
      expect(c.canContinueSky, isTrue);
      expect(c.skyContinueAdsLeft, 3);
      expect(await c.continueSkyWithFeather(), isTrue);
      expect(c.skyFeathers, 1);
      expect(c.skyClimb!.floor, 2);
      expect(c.skyClimb!.opened, [b2.entrance]);
      expect(c.skyClimb!.wind, SkyWalkRules.floor(2).wind);
      expect(c.skyStuck, isFalse);
    });

    test('광고: 섬이 한 번 뜰 때 3번 · 못 보면 그대로 · 깃털 없으면 깃털 이어하기 없음', () async {
      final b1 = SkyBoard.generate(5, 1);
      final c = await b83.onIsland(
          mats: const {},
          climb: SkyClimb(slot: b83.slotNowAm(), seed: 5, wind: 0, opened: [b1.entrance], hero: b1.entrance));
      expect(await c.continueSkyWithFeather(), isFalse);
      c.watchAd = (_) async => false;
      expect(await c.continueSkyWithAd(), isFalse);
      expect(c.skyContinueAdsLeft, 3);
      expect(c.skyClimb!.wind, 0);
      c.watchAd = (_) async => true;
      for (var i = 0; i < 3; i++) {
        expect(await c.continueSkyWithAd(), isTrue);
        expect(c.skyClimb!.wind, SkyWalkRules.floor(1).wind);
        // 다시 바람을 다 쓴 것처럼
        c.debugSetSkyWind(0);
      }
      expect(c.skyContinueAdsLeft, 0);
      expect(await c.continueSkyWithAd(), isFalse);
    });
  });

  group('#453 동료 「새로 옴」', () {
    test('모집으로 온 모험가 → 새로 옴 · 동료 탭을 열면 사라짐', () async {
      final c = await b53.opened();
      expect(c.hasNewAllies, isFalse); // 처음 둘(리안 · 가렌)은 새로 옴 아님
      final a = await c.recruit();
      expect(a, isNotNull);
      expect(c.allyIsNew(a!.id), isTrue);
      expect(c.hasNewAllies, isTrue);
      await c.seeNewAllies();
      expect(c.hasNewAllies, isFalse);
    });
  });

  test('#452 누르기 추가 일격 = 보통 공격의 1/40', () {
    expect(Battle.tapPower, 1 / 40);
    expect(Battle.tapComboStep, 0.02);
    expect(Battle.tapComboMax, 0.3);
  });

  test('#457 여관 광고 남은 횟수', () async {
    final c = await startVillage(12);
    expect(c.innAdsLeft, InnRules.adsPerRest);
  });
}
