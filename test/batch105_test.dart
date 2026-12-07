// 묶음 105: #540 묶음 104 답 정리 · #541 서버 안전장치 · #542 부정 방지 1단계 (앱 쪽 글)

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app_controller.dart';
import 'package:isekai_reality/core/rules/rules.dart';

void main() {
  group('#540', () {
    test('모험가(숨은 직업)는 「곧 열릴 것 같은 직업」에 나오지 않음 · 열리는 조건은 그대로', () {
      // 전투 · 거래 숙련이 가득해도 기본 직업만
      final near = JobRules.nearJobs((m) => 999, const {});
      expect(near, isNotEmpty);
      expect(near, isNot(contains(JobId.adventurer)));
      for (final j in near) {
        expect(JobRules.info(j).kind, JobKind.basic);
      }
      expect(JobRules.info(JobId.adventurer).masteries, [Mastery.combat, Mastery.trade]);
    });

    test('시험에서만 부르던 잿빛 싸움 시작 함수(startAshBattle)를 지움 · 화면이 쓰는 턴제는 그대로', () {
      final src = File('lib/controller/act2.dart').readAsStringSync();
      expect(src, isNot(contains('startAshBattle')));
      expect(src, contains('AshTurn? startAshTurn()'));
      for (final f in Directory('test').listSync().whereType<File>()) {
        if (f.path.endsWith('batch105_test.dart')) continue;
        expect(f.readAsStringSync(), isNot(contains('startAshBattle')), reason: f.path);
      }
    });
  });

  group('#541 서버 배포 설정', () {
    final fn = File('.github/workflows/functions.yml').readAsStringSync();

    test('실제 서버는 main 만 · wip 는 시험용 프로젝트가 있을 때만', () {
      expect(fn, contains("if: github.ref_name == 'main' || vars.FIREBASE_TEST_PROJECT != ''"));
      expect(fn, contains("P: \${{ github.ref_name == 'main' && 'arca-d0cab' || vars.FIREBASE_TEST_PROJECT }}"));
      expect(fn, isNot(contains('--project arca-d0cab')));
    });

    test('동시 처리 · 늘 1대 · 예약 작업 시간 · 진짜 앱 확인 막기', () {
      expect(fn, contains('--cpu 1 --concurrency 20 --min-instances 1 --max-instances 30 --timeout 540'));
      expect(fn, contains("(vars.APPCHECK_MODE || 'block')"));
      expect(fn, contains('APPCHECK_MODE: "%s"'));
      expect(fn, contains('--attempt-deadline 540s'));
    });

    test('예약 작업 설정이 실패하면 배포도 실패 (조용히 지나가지 않음)', () {
      final i = fn.indexOf('- name: 매일 예약 작업');
      expect(i, greaterThan(0));
      final next = fn.indexOf('- name:', i + 5);
      expect(fn.substring(i, next), isNot(contains('continue-on-error')));
    });

    test('운영 설정 · 점검 · 되살리기 문서 · 알림 4가지', () {
      final ops = File('.github/workflows/ops.yml').readAsStringSync();
      expect(ops, contains('python3 firebase/ops/apply.py'));
      expect(File('.github/workflows/ops-check.yml').existsSync(), isTrue);
      final apply = File('firebase/ops/apply.py').readAsStringSync();
      expect(apply, contains('--enable-pitr'));
      expect(apply, contains('--retention=7d'));
      expect(apply, contains('--budget-amount=200000KRW'));
      expect(apply, contains('percent=0.25'));
      expect(File('docs/backup_restore.md').readAsStringSync(), contains('gcloud firestore databases clone'));
      final alerts = Directory('firebase/ops/alerts').listSync().map((f) => f.uri.pathSegments.last).toSet();
      expect(alerts, {'errors.json', 'latency.json', 'crash.json', 'cron.json'});
    });
  });

  group('#542 거래소 하루 한도 (앱 글)', () {
    test('한도에 걸리면 숫자 없이 「내일 다시」', () {
      for (final code in ['day_list', 'day_buy', 'day_gold']) {
        final t = MarketOps.marketErrorText(code);
        expect(t, contains('내일'), reason: code);
        expect(RegExp(r'\d').hasMatch(t), isFalse, reason: '숨은 숫자 없음');
        expect(t, isNot(MarketOps.marketErrorText('???')));
      }
    });
  });
}
