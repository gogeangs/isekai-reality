// 묶음 104: #536 코드 정리 2단계 · #537 계절 꾸미기 · #539 iPhone 빌드 Xcode 고르기

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app_controller.dart';
import 'package:isekai_reality/core/rules/rules.dart';

import 'batch52_test.dart' as b52;
import 'batch56_test.dart' as b56;
import 'batch59_test.dart' as b59;
import 'support/fake_arca.dart';

void main() {
  setUp(() => b56.now = b52.t0);

  group('#537 계절 꾸미기', () {
    test('계절 · 그림 · 값', () {
      expect(GuildRules.decoSeasons, {
        'spring': [3, 4, 5],
        'summer': [6, 7, 8],
        'autumn': [9, 10, 11],
        'winter': [12, 1, 2],
      });
      for (final (id, art) in [
        ('spring', 'springTree'),
        ('summer', 'summerChime'),
        ('autumn', 'autumnLeaves'),
        ('winter', 'winterSnowman'),
      ]) {
        expect(GuildRules.decoImage(id), 'assets/images/deco_$art.webp');
        expect(File(GuildRules.decoImage(id)).existsSync(), isTrue, reason: art);
        expect(File('assets/images/deco_$id.webp').existsSync(), isFalse, reason: '엉뚱한 옛 그림은 지움');
        expect(GuildRules.seasonalDeco(id), isTrue);
      }
      expect(GuildRules.seasonalDeco('fountain'), isFalse);
      expect(GuildRules.decoInSeason('winter', DateTime(2026, 12, 7)), isTrue);
      expect(GuildRules.decoInSeason('winter', DateTime(2027, 2, 28)), isTrue);
      expect(GuildRules.decoInSeason('winter', DateTime(2027, 3, 1)), isFalse);
      expect(GuildRules.decoInSeason('spring', DateTime(2027, 3, 1)), isTrue);
      expect(GuildRules.decoInSeason('fountain', DateTime(2027, 7, 1)), isTrue);
      // 값: 지금 꾸미기 값(30 · 40 · 50)의 가운데 40 · 길드 Lv.8
      for (final i in [GuildShopItem.decoSpring, GuildShopItem.decoSummer, GuildShopItem.decoAutumn, GuildShopItem.decoWinter]) {
        final s = GuildRules.shop.firstWhere((x) => x.item == i);
        expect(s.seals, 40);
        expect(s.minLevel, 8);
      }
    });

    test('12월: 상점에 겨울 눈사람만 · 철 지난 것은 숨김 · 사면 회관에 · 3월엔 봄 나무', () async {
      b56.now = DateTime(2026, 12, 7, 12);
      final fa = FakeArca();
      final (g, _) = await b59.act4(state: b59.ch2Done.copyWith(seals: 200), arca: fa);
      await g.createGuild('계절 길드', emblem: 1, color: 1);
      fa.guildLevel = 8;
      await g.refreshGuild();
      final shown = g.guildShopShown.map((s) => s.item).toSet();
      expect(shown, contains(GuildShopItem.decoWinter));
      expect(shown, isNot(contains(GuildShopItem.decoSpring)));
      expect(shown, isNot(contains(GuildShopItem.decoSummer)));
      expect(shown, isNot(contains(GuildShopItem.decoAutumn)));
      expect(shown, contains(GuildShopItem.decoFountain));
      final spring = GuildRules.shop.firstWhere((x) => x.item == GuildShopItem.decoSpring);
      expect(g.guildShopBlock(spring), '이 계절이 지나 팔지 않아요');
      final winter = GuildRules.shop.firstWhere((x) => x.item == GuildShopItem.decoWinter);
      expect(g.guildShopBlock(winter), isNull);
      expect(await g.buyGuildShop(winter), isNull);
      expect(fa.guildDecos, contains('winter'));
      expect(GuildRules.errorText('out_of_season'), '이 계절이 지나 팔지 않아요');
    });
  });

  group('#536 정리', () {
    test('복합 직업 → 숨은 직업으로 합침 · 모험가는 「곧 열릴 직업」에 그대로', () {
      expect(JobKind.values, [JobKind.basic, JobKind.hidden]);
      expect(JobRules.info(JobId.adventurer).kind, JobKind.hidden);
      expect(JobRules.info(JobId.adventurer).masteries, [Mastery.combat, Mastery.trade]);
      final near = JobRules.nearJobs(
          (m) => m == Mastery.combat || m == Mastery.trade ? 60 : 0, {for (final j in JobRules.jobs) if (j.kind == JobKind.basic) j.id});
      expect(near, [JobId.adventurer], reason: '기본 직업을 다 가지면 모험가만 남음 (숨은 직업 가운데 숙련 조건이 있는 하나)');
    });

    test('큰 파일: lib 에 1,300줄 넘는 파일 없음', () {
      final big = <String>[];
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
        if (!f.path.endsWith('.dart')) continue;
        final n = f.readAsLinesSync().length;
        if (n > 1300) big.add('${f.path} $n');
      }
      expect(big, isEmpty);
      for (final p in [
        'lib/features/town/bag_tab/entry_sheet.dart',
        'lib/controller/startup.dart',
        'lib/controller/jobs_skills.dart',
        'lib/core/rules/pet_rules/data.dart',
        'lib/theme/ornaments/buttons.dart',
      ]) {
        expect(File(p).existsSync(), isTrue, reason: p);
      }
    });

    test('주석: 「묶음 N」 표시 없음', () {
      final tagged = <String>[];
      final re = RegExp(r'//.*묶음\s*\d');
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
        if (!f.path.endsWith('.dart')) continue;
        final lines = f.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          if (re.hasMatch(lines[i])) tagged.add('${f.path}:${i + 1}');
        }
      }
      expect(tagged, isEmpty);
    });
  });

  group('#539 Xcode', () {
    test('iPhone 빌드에서 Mac 서버 · Xcode 버전을 고를 수 있음 (저장소 변수 IOS_RUNNER · IOS_XCODE)', () {
      final y = File('.github/workflows/ios.yml').readAsStringSync();
      expect(y, contains("vars.IOS_RUNNER || 'macos-latest'"));
      expect(y, contains('vars.IOS_XCODE'));
      expect(y, contains('xcrun --sdk iphoneos --show-sdk-version'));
    });
  });
}
