import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app_config.dart';
import '../../app_controller.dart';
import '../../core/format.dart';
import '../../core/rules/legal_rules.dart';
import '../../data/device/device_links.dart';
import '../../theme/app_colors.dart';
import '../../theme/ornaments.dart';
import '../battle/auto_use_window.dart';
import '../notice/notice_screen.dart';
import '../legal/legal_screen.dart';
import 'account_section.dart';
import 'inquiry_screen.dart';
import '../../theme/top_notice.dart';

/// 설정: 이름 · 정령 이름 · 데이터 삭제 · 제외 구역 요청 · 앱 정보
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.controller, this.onBack});

  final AppController controller;

  /// 위쪽 톱니바퀴로 열었을 때 뒤로 가기
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          OrnateTopBar(title: '설정', onBack: onBack),
          const SizedBox(height: 8),
          // 묶음 55 #245: 로그인 · 백업 · 계정 삭제
          _Section(title: '계정', children: [AccountSection(controller: controller)]),
          _Section(
            title: '알림',
            children: [
              ListenableBuilder(
                listenable: controller,
                builder: (context, _) => SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: controller.gather.notify,
                  onChanged: controller.setWalkNotify,
                  title: const Text('걸을 때 알림 (길가의 발견·떠돌이 상인)',
                      style: TextStyle(color: AppColors.text, fontSize: 14)),
                  subtitle: const Text('밤 10시~아침 7시에는 보내지 않아요',
                      style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
                ),
              ),
            ],
          ),
          _Section(
            title: '전투',
            children: [
              ListenableBuilder(
                listenable: controller,
                builder: (context, _) => Column(children: [
                  // 11-11 #93: 전투·가방과 같은 자동 마시기 설정
                  ListTile(
                    key: const Key('settingsAutoUse'),
                    contentPadding: EdgeInsets.zero,
                    title: const Text('자동으로 마시기',
                        style: TextStyle(color: AppColors.text, fontSize: 14)),
                    subtitle: const Text('HP가 낮거나 상태 이상일 때 물약',
                        style: TextStyle(
                            color: AppColors.textMuted, fontSize: 12)),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text(
                          autoUseLabel(controller.alchemy.autoHp,
                              controller.alchemy.autoCure,
                              mp: controller.jobsOpen ? controller.alchemy.autoMp : 0,
                              short: true),
                          style: const TextStyle(
                              color: AppColors.goldBright,
                              fontWeight: FontWeight.w700)),
                      const Icon(Icons.chevron_right_rounded,
                          color: AppColors.gold),
                    ]),
                    onTap: () => showAutoUseWindow(context,
                        hp: controller.alchemy.autoHp,
                        cure: controller.alchemy.autoCure,
                        mp: controller.jobsOpen ? controller.alchemy.autoMp : null,
                        onMpChanged: (v) => controller.setAutoUse(mpPercent: v),
                        onChanged: (hp, cure) => controller.setAutoUse(
                            hpPercent: hp, cure: cure)),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('전투 속도 기본값',
                        style: TextStyle(color: AppColors.text, fontSize: 14)),
                    trailing: Wrap(spacing: 6, children: [
                      for (final fast in const [false, true])
                        ChoiceChip(
                          key: Key('settingsSpeed_${fast ? 2 : 1}'),
                          label: Text(fast ? '2배' : '1배'),
                          selected: controller.fastBattle == fast,
                          onSelected: (_) => controller.setFastBattle(fast),
                          selectedColor: AppColors.gold,
                          backgroundColor: AppColors.chipBg,
                          labelStyle: TextStyle(
                              color: controller.fastBattle == fast
                                  ? AppColors.night
                                  : AppColors.text,
                              fontWeight: FontWeight.w700),
                          showCheckmark: false,
                        ),
                    ]),
                  ),
                  SwitchListTile(
                    key: const Key('feelVibrate'),
                    contentPadding: EdgeInsets.zero,
                    value: controller.vibrate,
                    onChanged: controller.setVibrate,
                    title: const Text('진동',
                        style: TextStyle(color: AppColors.text, fontSize: 14)),
                    subtitle: const Text('때리고 막을 때, 채집할 때 손에 느껴져요',
                        style: TextStyle(
                            color: AppColors.textMuted, fontSize: 12)),
                  ),
                  // 묶음 90 #448: 화면 흔들림 (기기 「동작 줄이기」면 늘 없음)
                  SwitchListTile(
                    key: const Key('feelShake'),
                    contentPadding: EdgeInsets.zero,
                    value: controller.screenShake,
                    onChanged: controller.setScreenShake,
                    title: const Text('화면 흔들림',
                        style: TextStyle(color: AppColors.text, fontSize: 14)),
                    subtitle: const Text('세게 맞거나 큰 일격이 들어갈 때 화면이 흔들려요',
                        style: TextStyle(
                            color: AppColors.textMuted, fontSize: 12)),
                  ),
                  // 묶음 15 #103: 맞춤형 광고 (광고가 켜진 빌드만)
                  if (controller.adsReady)
                    SwitchListTile(
                      key: const Key('adPersonal'),
                      contentPadding: EdgeInsets.zero,
                      value: controller.adPersonal ?? false,
                      onChanged: controller.setAdPersonal,
                      title: const Text('맞춤형 광고',
                          style: TextStyle(color: AppColors.text, fontSize: 14)),
                      subtitle: const Text('내 관심사에 맞춘 광고를 보여 줘요',
                          style: TextStyle(
                              color: AppColors.textMuted, fontSize: 12)),
                    ),
                  // 묶음 102 #532: 「소리」를 배경음악 · 효과음 두 줄로 (켜기 · 끄기 + 크기)
                  _SoundRow(
                    rowKey: const Key('feelBgm'),
                    title: '배경음악',
                    subtitle: '내 음악이 나오고 있으면 틀지 않아요 · 휴대폰이 무음이면 나지 않아요',
                    on: controller.bgmOn,
                    volume: controller.bgmVolume,
                    onToggle: controller.setBgm,
                    onVolume: (v) => controller.setBgmVolume(v, save: false),
                    onVolumeEnd: controller.setBgmVolume,
                  ),
                  _SoundRow(
                    rowKey: const Key('feelSound'),
                    title: '효과음',
                    subtitle: '전투와 채집 효과음 · 휴대폰이 무음이면 나지 않아요',
                    on: controller.sound,
                    volume: controller.sfxVolume,
                    onToggle: controller.setSound,
                    onVolume: (v) => controller.setSfxVolume(v, save: false),
                    onVolumeEnd: controller.setSfxVolume,
                  ),
                ]),
              ),
            ],
          ),
          // 11-10 #24: 이름·정령 이름 바꾸기는 프로필로 옮겼다
          // 11-10 D1: 긴 설명 대신 한 줄 + 목록 항목
          _Section(
            title: '제외 구역 요청',
            children: [
              const _Note('게임이 열리면 안 되는 장소 알리기'),
              _Row(
                label: '요청하기',
                value: '',
                onTap: () => _requestExclusion(context),
              ),
            ],
          ),
          _Section(
            title: '내 데이터',
            children: [
              const _Note('기록은 휴대폰에 저장돼요. 로그인하면 서버에도 백업해요'),
              _Row(
                label: '자세히 보기',
                value: '',
                onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => const DataInfoScreen())),
              ),
              _Row(
                label: '휴대폰 설정 열기',
                value: '권한',
                onTap: () async {
                  final ok = await DeviceLinks.openAppSettings();
                  if (!ok && context.mounted) {
                    showTopNotice(context, '휴대폰 설정 앱에서 이 앱을 찾아 주세요');
                  }
                },
              ),
              _Row(
                label: '모든 기록 지우고 처음부터',
                value: '',
                danger: true,
                onTap: () => _confirmReset(context),
              ),
            ],
          ),
          _Section(
            title: '테스트 기록 보내기',
            children: [
              const _Note('하루별 기록을 복사해 설문에 붙여 주세요'),
              _Row(
                label: '기록 내보내기 (복사)',
                value: '',
                onTap: () async {
                  await Clipboard.setData(
                      ClipboardData(text: controller.exportRecordsCsv()));
                  if (context.mounted) {
                    showTopNotice(context, '기록을 복사했어요');
                  }
                },
              ),
            ],
          ),
          // 묶음 56 #248: 문의 (로그인 안 해도 됨, 답은 게임 안 우편)
          _Section(
            title: '문의',
            children: [
              _Row(
                key: const Key('settingsNotice'),
                label: '공지',
                value: '',
                onTap: () => NoticeScreen.open(context, controller),
              ),
              _Row(
                key: const Key('settingsInquiry'),
                label: '문의하기',
                value: '',
                onTap: () => InquiryScreen.open(context, controller),
              ),
            ],
          ),
          // 묶음 57: 약관 4개 (문서 원문) + 사업자 정보
          _Section(
            title: '약관 · 정책',
            children: [
              for (final d in const [LegalDoc.operation, LegalDoc.terms, LegalDoc.privacy, LegalDoc.locationTerms])
                _Row(
                  key: Key('settingsLegal_${d.name}'),
                  label: d.title,
                  value: '',
                  onTap: () => LegalScreen.open(context, d),
                ),
              Padding(
                key: const Key('settingsBusiness'),
                padding: const EdgeInsets.fromLTRB(4, 10, 4, 4),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (final l in LegalRules.businessLines)
                    Text(l, style: const TextStyle(color: AppColors.textMuted, fontSize: 12, height: 1.5)),
                ]),
              ),
            ],
          ),
          _Section(
            title: '앱 정보',
            children: [
              _Row(label: '버전', value: appVersionLabel),
              _Row(
                label: LegalDoc.credits.title,
                value: '',
                onTap: () => LegalScreen.open(context, LegalDoc.credits),
              ),
              _Row(
                label: '오픈소스 라이선스',
                value: '',
                onTap: () => showLicensePage(
                  context: context,
                  applicationName: '이세계가 현실이라면?',
                  applicationVersion: appVersionLabel,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _requestExclusion(BuildContext context) async {
    final ok = await DeviceLinks.openMail(
      to: kSupportContact,
      subject: '[제외 구역 요청] 이세계가 현실이라면?',
      body: _exclusionRequestText(),
    );
    if (ok || !context.mounted) return;
    // 메일 앱이 없으면 요청 내용을 복사해 둔다
    await Clipboard.setData(ClipboardData(text: _exclusionRequestText()));
    if (context.mounted) {
      showTopNotice(context, '메일 앱을 열 수 없어 요청 내용을 복사했어요. '
              '받는 곳: $kSupportContact');
    }
  }

  String _exclusionRequestText() {
    final fix = controller.lastFix;
    final where = fix == null
        ? '(장소 이름이나 주소를 적어 주세요)'
        : '현재 위치 ${fix.point.lat.toStringAsFixed(5)}, '
            '${fix.point.lng.toStringAsFixed(5)}';
    return '장소: $where\n'
        '이유: \n\n'
        '(추모 공간, 학교, 병원처럼 게임이 열리면 안 되는 곳을 알려 주세요. '
        '확인 후 몬스터·전투·이벤트를 두지 않는 제외 구역으로 정해요.)';
  }

  Future<void> _confirmReset(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => GameAlert(
        title: const Text('모든 기록을 지울까요?',
            style: TextStyle(color: AppColors.goldBright)),
        content: const Text(
          '레벨, 칭호, 하루 기록, 밝힌 지도가 모두 사라지고 되돌릴 수 없어요. '
          '건강 앱의 원래 기록은 지워지지 않아요.',
          style: TextStyle(color: AppColors.text),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('그만두기'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(
                foregroundColor: AppColors.danger),
            child: const Text('모두 지우기'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    // 설정은 위에 열린 화면이라, 지운 뒤 첫 화면(각성)이 보이게 먼저 닫는다
    if (context.mounted) {
      Navigator.of(context).popUntil((r) => r.isFirst);
    }
    await controller.resetAll();
  }

}

/// 묶음 102 #532: 켜기 · 끄기 + 크기 한 묶음 (크기는 숫자 없이 막대만)
class _SoundRow extends StatelessWidget {
  const _SoundRow({
    required this.rowKey,
    required this.title,
    required this.subtitle,
    required this.on,
    required this.volume,
    required this.onToggle,
    required this.onVolume,
    required this.onVolumeEnd,
  });

  final Key rowKey;
  final String title;
  final String subtitle;
  final bool on;
  final double volume;
  final ValueChanged<bool> onToggle;
  final ValueChanged<double> onVolume;
  final ValueChanged<double> onVolumeEnd;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SwitchListTile(
          key: rowKey,
          contentPadding: EdgeInsets.zero,
          value: on,
          onChanged: onToggle,
          title: Text(title, style: const TextStyle(color: AppColors.text, fontSize: 14)),
          subtitle: Text(subtitle, style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
        ),
        Row(children: [
          Icon(Icons.volume_down_rounded, size: 18, color: on ? AppColors.textMuted : AppColors.textMuted.withValues(alpha: 0.4)),
          Expanded(
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                activeTrackColor: AppColors.goldBright,
                inactiveTrackColor: AppColors.gold.withValues(alpha: 0.25),
                thumbColor: AppColors.goldBright,
                overlayShape: SliderComponentShape.noOverlay,
                trackHeight: 3,
              ),
              child: Slider(
                key: Key('${(rowKey as ValueKey).value}Volume'),
                value: volume.clamp(0.0, 1.0),
                onChanged: on ? onVolume : null,
                onChangeEnd: on ? onVolumeEnd : null,
              ),
            ),
          ),
          Icon(Icons.volume_up_rounded, size: 18, color: on ? AppColors.textMuted : AppColors.textMuted.withValues(alpha: 0.4)),
        ]),
        const SizedBox(height: 4),
      ]);
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: OrnatePanel(
       child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: AppText.title(19)),
          const SizedBox(height: 10),
          ...children,
        ],
       ),
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 2),
        child: Text(keepAll(text),
            style: const TextStyle(color: AppColors.textMuted, fontSize: 14)),
      );
}

class _Row extends StatelessWidget {
  const _Row(
      {super.key,
      required this.label,
      required this.value,
      this.onTap,
      this.danger = false});

  final String label;
  final String value;
  final VoidCallback? onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(children: [
          Expanded(
            child: Text(label,
                style: TextStyle(
                    color: danger ? AppColors.danger : AppColors.text)),
          ),
          Text(value, style: const TextStyle(color: AppColors.textMuted)),
          if (onTap != null)
            const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
        ]),
      ),
    );
  }
}

/// 내 데이터 자세히 보기 (설정에서 옮겨 온 설명)
class DataInfoScreen extends StatelessWidget {
  const DataInfoScreen({super.key});

  static const _paras = [
    '걸음은 휴대폰 안에서 계산해요. 로그인했을 때만 하루 걸음 수가 게임 기록과 함께 백업돼요.',
    '위치는 앱을 보고 있을 때만 써요. 방문 기록과 밝힌 지도는 휴대폰에 저장하고, 로그인했을 때만 게임 기록과 함께 백업해요.',
    '건강 앱·위치·알림 권한은 휴대폰 설정에서 언제든 끌 수 있어요.',
    '설정의 「모든 기록 지우고 처음부터」를 누르면 이 앱에 저장된 기록이 모두 지워져요. 건강 앱의 원래 기록은 그대로예요.',
    '로그인하면 게임 기록(레벨 · 하루 기록 · 밝힌 지도 칸 등)을 서버(Google Firebase, 서울)에 백업해요. 앱을 닫을 때와 10분마다 올리고, 계정 삭제를 요청하면 7일 뒤 지워져요.',
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: NightBackground(
        header: true,
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              OrnateTopBar(
                  title: '내 데이터',
                  onBack: () => Navigator.of(context).pop()),
              const SizedBox(height: 12),
              OrnatePanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final p in _paras)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Text(keepAll(p),
                            style: const TextStyle(
                                color: AppColors.text, height: 1.45)),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
