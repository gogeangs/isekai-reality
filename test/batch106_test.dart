// 묶음 106: #544 「곧 열릴 직업」 규칙 지움 · #545 약관 빈칸 · 시행일 알림 · #546 광고 ID 확인

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app_controller.dart';
import 'package:isekai_reality/core/models/mail_state.dart';
import 'package:isekai_reality/core/rules/rules.dart';
import 'package:isekai_reality/features/legal/legal_screen.dart';

import 'batch52_test.dart' as b52;
import 'batch56_test.dart' as b56;

void main() {
  setUp(() => b56.now = b52.t0);
  tearDown(() => b56.now = b52.t0);

  test('#544 「곧 열릴 것 같은 직업」 규칙 · 게터 없음', () {
    expect(File('lib/core/rules/job_rules.dart').readAsStringSync(), isNot(contains('nearJobs')));
    expect(File('lib/controller/jobs.dart').readAsStringSync(), isNot(contains('nearJobs')));
  });

  group('#545 약관', () {
    final privacy = File('assets/legal/privacy.txt').readAsStringSync();
    final location = File('assets/legal/location_terms.txt').readAsStringSync();
    final terms = File('assets/legal/terms.txt').readAsStringSync();

    test('빈칸 채움 · 자리표시 없음 · 전화번호 없음', () {
      expect(privacy, isNot(contains('<!--')));
      expect(privacy, contains('- 책임자: 김지원 (매니저)'));
      expect(location, contains('- 책임자: 김지원 (매니저)'));
      expect(terms, contains('개인정보 보호책임자 김지원(매니저)'));
      expect(LegalRules.businessLines.last, contains('김지원(매니저)'));
      expect(location, contains('확인자료는 기록한 날부터 6개월 보존한 뒤 파기합니다.'));
      expect(privacy, contains('대화 · 친구 기능을 쓰면 대화 글(세계 · 길드 · 파티 · 1:1)'));
      expect(privacy, contains('- 대화 · 친구 기록: 대화 글은 보낸 날부터 30일 뒤 자동으로 파기합니다.'));
      expect(privacy, contains('하루 금화 기록(금화 · 거래 지갑 · 레벨), 운영 우편으로 받은 금화, 거래소 하루 이용 횟수'));
      expect(privacy, contains('- 하루 금화 · 경제 기록: 8주 보관한 뒤 파기합니다.'));
      // 제3조 맨 끝은 백업 줄
      final s3 = privacy.substring(privacy.indexOf('## 제3조'), privacy.indexOf('## 제4조')).trim();
      expect(s3.split('\n').last, '- 파기한 기록도 장애 복구용 백업에는 최대 7일 남았다가 자동으로 지워집니다.');
      for (final t in [privacy, location, terms]) {
        expect(RegExp(r'0\d{1,2}-\d{3,4}-\d{4}').hasMatch(t), isFalse, reason: '전화번호 넣지 않음');
      }
    });

    test('시행일: 처리방침 · 위치 약관 12월 15일 · 이용약관 · 운영정책 그대로 · 서버 글 같음', () {
      expect(privacy, contains('이 방침은 2026년 12월 15일부터 적용합니다.'));
      expect(location, contains('이 약관은 2026년 12월 15일부터 적용합니다.'));
      expect(terms, contains('이 약관은 2026년 11월 18일부터 적용합니다.'));
      final j = jsonDecode(File('firebase/functions/src/legal_texts.json').readAsStringSync()) as Map;
      expect(j['privacy'], privacy);
      expect(j['location'], location);
      expect(j['terms'], terms);
      expect(j['policy'], File('assets/legal/operation.txt').readAsStringSync());
    });

    test('판: 처리방침 5 · 위치 약관 3 (알림만, 12-15) · 12-08 부터 한 알림', () {
      final p5 = LegalRules.history.firstWhere((v) => v.kind == LegalKind.privacy && v.version == 5);
      final l3 = LegalRules.history.firstWhere((v) => v.kind == LegalKind.location && v.version == 3);
      for (final v in [p5, l3]) {
        expect(v.effective, DateTime(2026, 12, 15));
        expect(v.noticeOnly, isTrue);
        expect(v.notice, LegalRules.v12Notice);
        expect(v.noticeFrom, DateTime(2026, 12, 8));
      }
      expect(LegalRules.history.where((v) => v.kind == LegalKind.terms).last.version, 2, reason: '이용약관은 판 그대로');
      expect(LegalRules.notices(DateTime(2026, 12, 7, 23)), isEmpty);
      expect(LegalRules.notices(DateTime(2026, 12, 8, 0, 1)).map((v) => v.key).toSet(), {'privacy@5', 'location@3'});
      expect(LegalRules.notices(DateTime(2026, 12, 14, 23)).length, 2);
      expect(LegalRules.notices(DateTime(2026, 12, 15, 0, 1)), isEmpty, reason: '적용일부터는 알림 끝');
      // 알림만이라 다시 동의 없음
      expect(LegalRules.needed({for (final k in LegalKind.values) k: 4}, DateTime(2026, 12, 16)), isEmpty);
      expect(LegalRules.v12Notice,
          '개인정보처리방침 · 위치정보 이용약관이 12월 15일부터 바뀌어요(책임자 직위 · 대화 기록 보관 기간 · 위치 확인자료 보존 기간 · 금화 기록 보관 기간을 적었어요)');
    });

    test('앱: 배너 하나 · 우편 하나 · 닫으면 둘 다 닫힘', () async {
      b56.now = DateTime(2026, 12, 8, 12);
      final (c, _) = await b56.start(store: b52.account(level: 20), login: false);
      expect(c.legalBanner?.notice, LegalRules.v12Notice);
      await c.checkLegalNotices();
      final legal = c.mail.mails.where((m) => m.kind == MailKind.notice && m.id.startsWith('legal_')).toList();
      expect(legal.length, 1);
      expect(legal.single.body, contains(LegalRules.v12Notice));
      await c.checkLegalNotices();
      expect(c.mail.mails.where((m) => m.id.startsWith('legal_')).length, 1, reason: '다시 켜도 한 번');
      await c.dismissLegalBanner(c.legalBanner!);
      expect(c.legalBanner, isNull, reason: '처리방침 · 위치 약관 배너가 함께 닫힘');
    });

    test('약관 화면 판 줄: 알림 기간엔 새 판 적용일 (글과 같게)', () {
      expect(LegalScreen.versionLabel(LegalKind.privacy, DateTime(2026, 12, 8, 12)), '2026년 12월 15일부터 적용 · 5판 (바뀌기 전 알림 중)');
      expect(LegalScreen.versionLabel(LegalKind.privacy, DateTime(2026, 12, 7, 12)), '2026년 11월 25일부터 적용 · 4판');
      expect(LegalScreen.versionLabel(LegalKind.location, DateTime(2026, 12, 16)), '2026년 12월 15일부터 적용 · 3판');
      expect(LegalScreen.versionLabel(LegalKind.terms, DateTime(2026, 12, 8)), '2026년 11월 18일부터 적용 · 2판');
    });

    test('할 일 문서: 신고번호 대기 끝', () {
      final t = File('docs/later_tasks.md').readAsStringSync();
      expect(t, isNot(contains('방송미디어통신위원회 답변 대기')));
      expect(t, contains('제12284호'));
    });
  });

  group('#546 광고 ID', () {
    test('옛 계정 값이 코드 · 설정 · 문서에 없음 · 빌드 기록에 계정 끝 4자리', () {
      const old = '8720405407394137';
      for (final dir in ['lib', 'tool', '.github', 'docs', 'ios', 'android', 'assets', 'firebase/functions/src']) {
        final d = Directory(dir);
        if (!d.existsSync()) continue;
        for (final f in d.listSync(recursive: true).whereType<File>()) {
          if (f.path.contains('/build/') || f.path.contains('node_modules') || f.path.endsWith('.webp') || f.path.endsWith('.png') || f.path.endsWith('.ttf') || f.path.endsWith('.mp3') || f.path.endsWith('.ogg')) continue;
          String s;
          try {
            s = f.readAsStringSync();
          } catch (_) {
            continue;
          }
          expect(s, isNot(contains(old)), reason: f.path);
        }
      }
      for (final w in ['ios.yml', 'android.yml']) {
        expect(File('.github/workflows/$w').readAsStringSync(), contains('python3 tool/ad_ids.py'), reason: w);
      }
      final ad = File('tool/ad_ids.py').readAsStringSync();
      expect(ad, contains('v[-4:]'));
      expect(File('lib/data/ads/rewarded_ads.dart').readAsStringSync(), contains("String.fromEnvironment('ADS_REAL') == '1'"));
    });
  });
}
