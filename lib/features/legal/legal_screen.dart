import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/rules/legal_rules.dart';
import '../../theme/app_colors.dart';
import '../../theme/ornaments.dart';

enum LegalDoc {
  privacy('개인정보 처리방침', 'assets/legal/privacy.txt'),
  operation('운영정책', 'assets/legal/operation.txt'),
  terms('이용약관', 'assets/legal/terms.txt'),
  locationTerms('위치기반서비스 이용약관', 'assets/legal/location_terms.txt'),
  credits('만든 사람들', 'assets/legal/credits.txt');

  const LegalDoc(this.title, this.asset);
  final String title;
  final String asset;

  /// 판 · 적용일이 있는 문서
  LegalKind? get kind => switch (this) {
        privacy => LegalKind.privacy,
        operation => LegalKind.operation,
        terms => LegalKind.terms,
        locationTerms => LegalKind.location,
        credits => null,
      };

  static LegalDoc of(LegalKind k) => values.firstWhere((d) => d.kind == k);
}

/// 약관 보기. 앱에 함께 넣은 글(assets/legal)을 그대로 보여 준다.
/// '# ' 줄은 빼고, '## ' 줄은 조 제목으로 굵게 표시한다.
class LegalScreen extends StatelessWidget {
  const LegalScreen({super.key, required this.doc});

  final LegalDoc doc;

  static Future<void> open(BuildContext context, LegalDoc doc) =>
      Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => LegalScreen(doc: doc)));

  static Future<void> openKind(BuildContext context, LegalKind k) => open(context, LegalDoc.of(k));

  /// 판 줄: 바뀌기 전 알림 기간에는 글(새 판)과 맞게 새 판 적용일을 보여 줌
  static String versionLabel(LegalKind k, DateTime now) {
    final up = LegalRules.upcoming(k, now);
    if (up != null) return '${LegalRules.dateLabel(up.effective)}부터 적용 · ${up.version}판 (바뀌기 전 알림 중)';
    final cur = LegalRules.current(k, now);
    return '${LegalRules.dateLabel(cur.effective)}부터 적용 · ${cur.version}판';
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Scaffold(
      backgroundColor: AppColors.deepNight,
      body: NightBackground(
        child: FutureBuilder<String>(
          future: rootBundle.loadString(doc.asset),
          builder: (context, snap) {
            final lines = (snap.data ?? '').split('\n');
            return ListView(
              padding: EdgeInsets.fromLTRB(16, top + 6, 16, 32),
              children: [
                OrnateTopBar(
                  title: doc.title,
                  onBack: () => Navigator.of(context).maybePop(),
                ),
                const SizedBox(height: 8),
                if (doc.kind case final k?)
                  Text(versionLabel(k, DateTime.now()),
                      key: const Key('legalVersion'),
                      style: const TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
                // 「<!-- 자리 … -->」 줄은 문안 자리 표시 (보이지 않음)
                for (final line in lines.where((l) => !l.trim().startsWith('<!--')))
                  if (line.startsWith('# '))
                    const SizedBox.shrink()
                  else if (line.startsWith('## '))
                    Padding(
                      padding: const EdgeInsets.only(top: 14, bottom: 4),
                      child: Text(line.substring(3),
                          style: AppText.title(16, color: AppColors.goldBright)),
                    )
                  else if (line.trim().isEmpty)
                    const SizedBox(height: 6)
                  else
                    Text(line,
                        style: const TextStyle(
                            color: AppColors.text, fontSize: 14, height: 1.5)),
              ],
            );
          },
        ),
      ),
    );
  }
}
