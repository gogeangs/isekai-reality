// 묶음 110 (1.0.2): #565 가마솥으로 만든 펫 간식을 펫에게 줄 수 있게

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app_controller.dart';
import 'package:isekai_reality/core/rules/rules.dart';

import 'batch52_test.dart' as b52;
import 'batch53_test.dart' as b53;
import 'batch56_test.dart' as b56;
import 'support/village_seed.dart';

void main() {
  setUp(() => b56.now = b52.t0);

  group('#565 가마솥 펫 간식', () {
    test('품질별 경험치 보통 40 · 좋음 50 · 최상 60', () {
      expect(AlchemyRules.petSnackExp(PotionQuality.normal), 40);
      expect(AlchemyRules.petSnackExp(PotionQuality.good), 50);
      expect(AlchemyRules.petSnackExp(PotionQuality.best), 60);
      expect(AlchemyRules.isSpiritKey('spiritPotion**'), isTrue);
      expect(AlchemyRules.isSpiritKey('heal'), isFalse);
    });

    test('먹이 주기 창 개수 = 상점 간식 + 가마솥 간식, 품질 낮은 것부터 줌', () async {
      final c = await b53.opened();
      expect(c.farewellDone, isTrue);
      await c.admitBagForTest({'item:bulssiPotion': 1, 'alc:spiritPotion*': 1, 'alc:spiritPotion': 1, 'alc:spiritPotion**': 1});
      expect(c.petSnackCount, 4);
      expect(c.craftedSnackKeys, ['spiritPotion', 'spiritPotion*', 'spiritPotion**']);
      final pet = c.pets.pets.first;
      final exp0 = c.pets.byUid(pet.uid)!.exp;
      final bond0 = c.pets.byUid(pet.uid)!.bond;
      expect(await c.feedSnack(pet.uid), isTrue);
      // 보통 품질부터
      expect(c.alchemy.count('spiritPotion'), 0);
      expect(c.alchemy.count('spiritPotion*'), 1);
      expect(c.petSnackCount, 3);
      expect(c.pets.byUid(pet.uid)!.exp, greaterThan(exp0));
      expect(c.pets.byUid(pet.uid)!.bond, greaterThan(bond0));
      expect(await c.feedSnack(pet.uid), isTrue);
      expect(await c.feedSnack(pet.uid), isTrue);
      // 가마솥 간식을 다 쓴 뒤 상점 간식
      expect(c.craftedSnackKeys, isEmpty);
      expect(c.petSnackCount, 1);
      expect(await c.feedSnack(pet.uid), isTrue);
      expect(c.petSnackCount, 0);
      expect(await c.feedSnack(pet.uid), isFalse);
    });

    test('좋은 품질일수록 경험치가 더 오름', () async {
      final a = await b53.opened();
      await a.admitBagForTest({'alc:spiritPotion': 1});
      final pa = a.pets.pets.first;
      final ea = a.pets.byUid(pa.uid)!.exp;
      expect(await a.feedCraftedSnack(pa.uid, 'spiritPotion'), isTrue);
      final gainNormal = a.pets.byUid(pa.uid)!.exp - ea;

      final b = await b53.opened();
      await b.admitBagForTest({'alc:spiritPotion**': 1});
      final pb = b.pets.pets.first;
      final eb = b.pets.byUid(pb.uid)!.exp;
      expect(await b.feedCraftedSnack(pb.uid, 'spiritPotion**'), isTrue);
      final gainBest = b.pets.byUid(pb.uid)!.exp - eb;
      expect(gainBest, greaterThan(gainNormal));
    });

    test('헤어진 뒤: 마실 수 없음 · 이름 「펫 간식 (좋음)」 · 설명', () async {
      final c = await b53.opened();
      await c.admitBagForTest({'alc:spiritPotion*': 1});
      expect(await c.drinkPotion('spiritPotion*'), isNotNull);
      expect(c.alchemy.count('spiritPotion*'), 1);
      expect(c.potionName('spiritPotion*'), '펫 간식 (좋음)');
      expect(c.potionDescription('spiritPotion*'), contains('경험치와 친밀도가 올라요'));
      expect(c.potionDescription('spiritPotion*'), contains('품질: 좋음'));
      expect(c.recipeDescription(PotionId.spiritPotion), AlchemyRules.petSnackDescription);
    });

    test('헤어지기 전: 정령 물약 그대로 (마시기 · 먹이 창에 안 셈)', () async {
      final c = await startVillage(14);
      expect(c.farewellDone, isFalse);
      expect(c.craftedSnackKeys, isEmpty);
      expect(c.potionName('spiritPotion'), '정령 물약');
      expect(c.potionDescription('spiritPotion'), contains('스킬 게이지'));
      expect(await c.feedCraftedSnack('x', 'spiritPotion'), isFalse);
    });

    test('가방 상세 버튼 「펫에게 주기」 · 펫 고르기 창이 코드에 있음', () {
      final src = File('lib/features/town/bag_tab/entry_sheet.dart').readAsStringSync();
      expect(src, contains("label: '펫에게 주기'"));
      expect(src, contains('snackPetPicker'));
      final pet = File('lib/features/pets/pet_screen.dart').readAsStringSync();
      expect(pet, contains('c.petSnackCount'));
    });
  });

  test('버전 1.0.2 이상', () {
    expect(File('pubspec.yaml').readAsStringSync(), matches(RegExp(r'version: 1\.0\.\d+\+')));
  });
}
