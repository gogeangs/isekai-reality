// 묶음 96 #484: 3막 싸움에서 내 장비도 닳음 (필드 1 · 요새 층 · 보스 2 · 지면 +2 한 번) · 동료 장비는 절반

import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app_controller.dart';
import 'package:isekai_reality/core/models/armory.dart';
import 'package:isekai_reality/core/rules/rules.dart';
import 'package:isekai_reality/data/storage/record_store.dart';

import 'batch52_test.dart' as b52;
import 'batch53_test.dart' as b53;
import 'batch95_test.dart' as t95;

/// 3막 계정: 내가 입은 갑옷 [mine] · 동료(첫째)가 입은 갑옷 [ally]
Future<AppController> wearAccount({int mine = 100, int ally = 100, double carry = 0, bool boss = false}) async {
  final c0 = await t95.act3With(choice: 'garen');
  final store = c0.store as InMemoryRecordStore;
  await store.saveJson(
      'armory',
      Armory(
        items: [
          EquipItem(uid: 'me', base: EquipBase.armor, grade: EquipGrade.blue, durability: mine),
          EquipItem(uid: 'al', base: EquipBase.armor, grade: EquipGrade.blue, durability: ally, wearCarry: carry),
        ],
        equipped: const {EquipSlot.body: 'me'},
        nextId: 10,
      ).toJson());
  if (boss) {
    await store.saveJson('act3', c0.act3.copyWith(energy: 100, flags: {...c0.act3.flags, 'den', 'lamp'}).toJson());
  }
  final c = (await b52.start(store)).$1;
  expect(await c.equipAlly(c.partyAllies.first.id, 'al'), isTrue);
  return c;
}

int mineDur(AppController c) => c.armory.byUid('me')!.durability;
EquipItem allyItem(AppController c) => c.act3.ally(c.partyAllies.first.id)!.gear.firstWhere((g) => g.uid == 'al');

Future<void> field(AppController c, {bool win = true}) async {
  final b = c.startAct3Fight('baldrin_ashplain')!;
  win ? b53.win(b) : b53.lose(b);
  await c.finishAct3Fight(b);
}

void main() {
  group('#484 3막 장비 닳기', () {
    test('필드: 내 장비 1 · 동료 0.5 (반은 쌓아 두었다가 1이 되면 1)', () async {
      final c = await wearAccount();
      await field(c);
      expect(mineDur(c), 99);
      expect(allyItem(c).durability, 100);
      expect(allyItem(c).wearCarry, 0.5);
      await field(c);
      expect(mineDur(c), 98);
      expect(allyItem(c).durability, 99);
      expect(allyItem(c).wearCarry, 0);
    });

    test('보스(요새 층 · 보스): 내 장비 2 · 동료 1', () async {
      final c = await wearAccount(boss: true);
      final b = c.startEncounter(c.denFight)!;
      b53.win(b);
      await c.finishAct3Fight(b);
      expect(mineDur(c), 98);
      expect(allyItem(c).durability, 99);
      expect(Act3Rules.fightWear(true), EquipmentRules.dungeonWear);
      expect(Act3Rules.fightWear(false), EquipmentRules.fieldWear);
    });

    test('지면: 내 장비 1 + 2 (한 번만) · 동료 (1 + 2)의 절반', () async {
      final c = await wearAccount();
      await field(c, win: false);
      expect(mineDur(c), 100 - EquipmentRules.fieldWear - RuleConstants.defeatExtraWear);
      expect(allyItem(c).durability, 99);
      expect(allyItem(c).wearCarry, 0.5);
    });

    test('0까지: 내 장비 필드 100번 · 요새 층 50번 / 동료 필드 200번 · 요새 층 100번', () {
      int fights(int n, {bool ally = false}) {
        var d = 100, k = 0;
        var carry = 0.0;
        while (d > 0) {
          k++;
          if (ally) {
            (d, carry) = Act3Rules.allyWearStep(d, carry, n);
          } else {
            d -= n;
          }
        }
        return k;
      }

      expect(fights(1), 100);
      expect(fights(2), 50);
      expect(fights(1, ally: true), 200);
      expect(fights(2, ally: true), 100);
    });

    test('남은 몫은 저장 · 수리하면 0 · 0이 되면 망가짐 알림', () async {
      final c = await wearAccount(ally: 1, carry: 0.5);
      expect(allyItem(c).wearCarry, 0.5);
      expect(EquipItem.fromJson(allyItem(c).toJson())!.wearCarry, 0.5);
      await field(c);
      expect(allyItem(c).durability, 0);
      expect(c.takeAllyBroken(), hasLength(1));
      expect(await c.repairAllyGear(c.partyAllies.first.id, 'al'), isTrue);
      expect(allyItem(c).durability, EquipmentRules.maxDurability);
      expect(allyItem(c).wearCarry, 0);
      await field(c);
      expect(allyItem(c).wearCarry, 0.5);
    });
  });
}
