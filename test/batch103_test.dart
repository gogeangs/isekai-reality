// 묶음 103: #535 코드 정리 1단계 — 은퇴 직업 지우기 · 안 쓰는 그림 · 패키지

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app_controller.dart';
import 'package:isekai_reality/core/rules/rules.dart';

import 'batch52_test.dart' as b52;
import 'batch56_test.dart' as b56;

void main() {
  setUp(() => b56.now = b52.t0);

  group('#535 ④ 은퇴 직업', () {
    const retired = ['weaponsmith', 'runesmith', 'healer', 'hunter', 'beastKnight', 'potionMerchant'];

    test('직업 목록에서 빠지고, 같은 이름의 숨은 짝은 그대로', () {
      final names = JobId.values.map((j) => j.name).toSet();
      for (final r in [...retired, 'jeweler', 'peddler', 'pathfinder']) {
        expect(names, isNot(contains(r)), reason: r);
        expect(JobPairRules.removedJobs, contains(r));
      }
      // 무기 장인 · 룬 대장장이 · 물약 상인 · 마수 기사 짝은 남고, 옛 직업 고유 기술을 이어받음
      for (final p in ['weaponsmith', 'runesmith', 'potionMerchant', 'beastKnight']) {
        final sp = JobPairRules.specials.firstWhere((x) => x.id == p);
        expect(sp.trait, isTrue, reason: p);
        expect(File('assets/images/${sp.title}.webp').existsSync(), isTrue, reason: sp.title);
      }
      expect(JobPairRules.specials.where((x) => x.trait).length, 4);
      for (final r in retired) {
        expect(File('assets/images/job_$r.webp').existsSync(), isFalse, reason: r);
      }
    });

    test('주 직업이 은퇴 직업인 시험 계정: 각성 전으로 · 쓴 포인트 모두 돌려줌 · 숨은 짝 기록은 그대로', () async {
      final s = b52.account(level: 30);
      await s.saveJson('jobs', {
        'awakened': true,
        'main': 'weaponsmith',
        'subs': ['healer'],
        'owned': ['weaponsmith', 'healer', 'warrior'],
        'learned': {'masterSlash': 2, 'rush': 2},
        'drill': {'weaponsmith': 3},
        'loadout': ['job:rush'],
        'pairs': ['weaponsmith'],
        'v57': true,
        'v31': true,
      });
      final (c, _) = await b52.start(s);
      expect(c.jobState.awakened, isFalse);
      expect(c.mainJob, isNull);
      expect(c.jobState.subs, isEmpty);
      expect(c.jobState.owned, ['warrior']);
      expect(c.jobState.drill, isEmpty);
      expect(c.jobState.learned, isEmpty);
      expect(c.skillPointsSpentAll, 0, reason: '쓴 포인트를 모두 돌려받음');
      expect(c.jobState.pairs, ['weaponsmith'], reason: '「무기 장인」 짝 칭호 기록은 그대로');
      // 다시 켜도 그대로
      final (c2, _) = await b52.start(s);
      expect(c2.jobState.awakened, isFalse);
      expect(c2.jobState.owned, ['warrior']);
    });

    test('보조만 은퇴 직업이면 보조만 빼고 각성은 그대로', () async {
      final s = b52.account(level: 30);
      await s.saveJson('jobs', {
        'awakened': true,
        'main': 'warrior',
        'subs': ['hunter'],
        'owned': ['warrior', 'hunter', 'potionMerchant'],
        'learned': {'rush': 2},
        'drill': {'warrior': 1, 'hunter': 2},
        'v57': true,
        'v31': true,
      });
      final (c, _) = await b52.start(s);
      expect(c.jobState.awakened, isTrue);
      expect(c.mainJob, JobId.warrior);
      expect(c.jobState.subs, isEmpty);
      expect(c.jobState.owned, ['warrior']);
      expect(c.jobState.drill, {'warrior': 1});
    });

    test('짝 효과: 대장장이 + 전사(무기 장인 짝)면 옛 무기 장인 고유 기술이 주 직업처럼, 아니면 없음', () async {
      final s = b52.account(level: 30);
      await s.saveJson('jobs', {
        'awakened': true,
        'main': 'blacksmith',
        'subs': ['warrior'],
        'owned': ['blacksmith', 'warrior'],
        'v57': true,
        'v31': true,
      });
      final (c, _) = await b52.start(s);
      expect(c.activePair?.id, 'weaponsmith');
      expect(c.pairTrait('weaponsmith'), JobRules.mainTrait);
      expect(c.pairTrait('runesmith'), 0);
      expect(c.pairTrait('paladin'), 0, reason: '옛 직업을 이어받지 않는 짝');
    });
  });

  group('#535 ② ③ 그림 · 패키지', () {
    test('지운 그림 14장 · 남긴 그림', () {
      for (final n in [
        'badge_gate', 'deco_autumnLeaves', 'deco_springTree', 'deco_summerChime', 'deco_winterSnowman',
        'icon_study', 'icon_sun', 'logo_small',
      ]) {
        expect(File('assets/images/$n.webp').existsSync(), isFalse, reason: n);
      }
      // 이름을 만들어 부르는 그림은 남음 (상태창 지친 모습 · 길드 꾸미기)
      expect(File('assets/images/hero_stand_tired_female.webp').existsSync(), isTrue);
      expect(File('assets/images/deco_fountain.webp').existsSync(), isTrue);
      expect(File('assets/images/deco_lanternString.webp').existsSync(), isTrue);
    });

    test('path_provider 지움', () {
      expect(File('pubspec.yaml').readAsStringSync(), isNot(contains('path_provider')));
    });
  });
}
