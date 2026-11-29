import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app_controller.dart';
import 'package:isekai_reality/core/rules/rules.dart';
import 'package:isekai_reality/data/storage/record_store.dart';

import 'batch52_test.dart' as b52;
import 'batch57_regions_test.dart' as r57;
import 'batch85_test.dart' show awakened;
import 'batch87_test.dart' show lamp, storyAlly, until;

/// 묶음 88: 3막 적 레벨 상한 · 지역 마을 가게 흥정 · 턴제 대사 말투
void main() {
  test('#440 3막 적 레벨 = min(max(내 레벨, 지역 레벨), 지역 레벨 + 5)', () {
    expect(Act3Rules.foeLevel(18, 21), 21);
    expect(Act3Rules.foeLevel(24, 21), 24);
    expect(Act3Rules.foeLevel(31, 21), 26);
    expect(Act3Rules.foeLevel(40, 29), 34);
  });

  test('#441 지역 마을 가게(흑등 상회 값 포함)도 흥정 값 · 깎인 값만 냄', () async {
    final r = RegionRules.all.first;
    final c0 = await r57.inRegion(r, more: {'${r.prefix}:arrive', '${r.prefix}:first'});
    await c0.store.saveJson('jobs', awakened()['jobs'] as Map<String, dynamic>);
    final c = (await b52.start(c0.store as InMemoryRecordStore)).$1;
    final item = c.regionShopItems(r).first;
    final list = c.regionListPrice(r, item);
    expect(c.regionPrice(r, item), list);
    expect(await c.buyBook(JobSkill.bookHaggle), isTrue);
    await c.raiseSkill(JobSkill.bookHaggle);
    await c.raiseSkill(JobSkill.bookHaggle);
    final want = (list * (1 - JobRules.haggleCut(3))).floor().clamp(1, list);
    expect(c.regionPrice(r, item), want);
    final g = c.player.gold;
    final (bought, _) = await c.regionBuyMany(r, item, 2);
    expect(bought, 2);
    expect(c.player.gold, g - want * 2);
    expect(c.regionMaxBuy(r, item), lessThanOrEqualTo(c.player.gold ~/ want));
  });

  test('#442 세라 · 테오 대사 존댓말', () {
    final t = lamp(LampBoss.captain, allies: [storyAlly(StoryAlly.sera)]);
    until(t, LampIntent.counter);
    t.allies[0].wait = 0;
    final ev = t.act(LampCmd.ally0);
    expect(ev.any((e) => e.text == '세라: 「대장님, 그 창은 제가 받겠습니다. 근위대의 맹세는 끝나지 않았습니다.」'), isTrue);
    final o = lamp(LampBoss.orben, allies: [storyAlly(StoryAlly.teo)]);
    o.foeHp = (o.foeMax * 0.6).round();
    o.act(LampCmd.guard);
    o.foeHp = (o.foeMax * 0.3).round();
    o.hp = o.heroMaxHp;
    final ev2 = o.act(LampCmd.strike);
    expect(ev2.any((e) => e.text == '테오: 「문은 제가 지켰습니다. 이번엔 빛을 지킬 차례입니다.」'), isTrue);
  });
}
