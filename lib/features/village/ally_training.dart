import 'package:flutter/material.dart' hide Element;

import '../../app_controller.dart';
import '../../core/format.dart';
import '../../core/models/act3_state.dart';
import '../../core/rules/rules.dart';
import '../../theme/app_colors.dart';
import '../../theme/ornaments.dart';
import '../../theme/top_notice.dart';
import '../act3/act3_screen.dart' show AllyFace;
import '../act3/ally_screens.dart' show AllyStars;

const List<String> _statNames = ['힘', '체력', '민첩', '지능'];

String _left(Duration d) {
  final h = d.inHours, m = d.inMinutes % 60;
  if (h > 0) return '$h시간 $m분';
  return '${m < 1 ? 1 : m}분';
}

/// #557 훈련장 「동료 훈련」 탭 (3막이 열린 뒤에만 보임)
class AllyTrainingTab extends StatelessWidget {
  const AllyTrainingTab({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final busy = [
      for (final id in c.allyTrainIds)
        if (c.act3.ally(id) case final a?) a,
    ];
    final free = [
      for (final a in c.allies)
        if (!c.allyTrainIds.contains(a.id)) a,
    ];
    final perDay = c.allyTrainPerDay;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _Note(perDay >= 2
          ? '하루 두 명까지 함께 · 8시간 뒤 동료가 자라요 · 그동안 싸움 · 마차 임무는 쉬어요'
          : '하루 한 명 · 8시간 뒤 동료가 자라요 · 그동안 싸움 · 마차 임무는 쉬어요'),
      const SizedBox(height: 8),
      for (final a in busy) ...[
        _busyRow(context, a),
        const SizedBox(height: 6),
      ],
      if (c.allyTrainLeftToday <= 0)
        const OrnatePanel(
          key: Key('allyTrainedToday'),
          child: KText('오늘 동료 훈련은 끝났어요 · 내일 다시',
              textAlign: TextAlign.center, style: TextStyle(color: AppColors.text, fontSize: 14)),
        )
      else if (free.isEmpty)
        const OrnatePanel(
          child: KText('함께하는 동료가 생기면 맡길 수 있어요',
              textAlign: TextAlign.center, style: TextStyle(color: AppColors.text, fontSize: 14)),
        )
      else
        for (final a in free) ...[
          _freeRow(context, a),
          const SizedBox(height: 6),
        ],
    ]);
  }

  Widget _busyRow(BuildContext context, AllyData a) {
    final c = controller;
    final left = c.allyTrainingLeft(a.id);
    return OrnatePanel(
      key: Key('allyTraining_${a.id}'),
      highlight: true,
      child: Row(children: [
        AllyFace(look: c.allyLook(a), size: 56),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(a.name, style: AppText.name(size: 16, color: AppColors.text)),
            AllyStars(star: c.allyStar(a), size: 12),
            const SizedBox(height: 2),
            Text(left != null ? '훈련 중 · ${_left(left)} 남음' : '훈련을 마쳤어요',
                key: Key('allyTrainingLeft_${a.id}'),
                style: const TextStyle(color: AppColors.goldBright, fontSize: 13, fontWeight: FontWeight.w800)),
          ]),
        ),
        if (left == null)
          SizedBox(
            width: 104,
            child: GoldButton(
              key: Key('allyTrainClaim_${a.id}'),
              label: '데려오기',
              height: 42,
              fontSize: 16,
              onPressed: () async {
                final r = await c.claimAllyTraining(a.id);
                if (r == null || !context.mounted) return;
                await showAllyTrainResult(context, c, r);
              },
            ),
          ),
      ]),
    );
  }

  Widget _freeRow(BuildContext context, AllyData a) {
    final c = controller;
    final block = c.allyTrainBlock(a);
    final gold = c.allyTrainGold(a);
    final inParty = c.act3.party.contains(a.id);
    return OrnatePanel(
      key: Key('trainAlly_${a.id}'),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      child: Row(children: [
        Opacity(opacity: block == null ? 1 : 0.5, child: AllyFace(look: c.allyLook(a), size: 46)),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Flexible(
                child: Text(a.name,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.name(size: 15, color: AppColors.text)),
              ),
              const SizedBox(width: 4),
              AllyStars(star: c.allyStar(a), size: 11),
            ]),
            Text(
                'Lv.${a.level} · ${c.allyJobName(a)}${inParty ? ' · 함께 가는 중' : ''}'
                '${block == null || block == '금화가 모자라요' ? '' : ' · $block'}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
          ]),
        ),
        SizedBox(
          width: 96,
          child: FrameButton(
            key: Key('trainAllyGo_${a.id}'),
            label: '금화 $gold',
            height: 38,
            onPressed: () => _start(context, a),
          ),
        ),
      ]),
    );
  }

  Future<void> _start(BuildContext context, AllyData a) async {
    final c = controller;
    final block = c.allyTrainBlock(a);
    if (block != null) {
      showTopNotice(context, block, icon: Icons.info_outline_rounded);
      return;
    }
    if (c.act3.party.contains(a.id)) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (d) => GameAlert(
          key: const Key('allyTrainPartyAsk'),
          title: Text('동료 훈련', style: AppText.title(18)),
          content: KText('${josa(a.name, '을/를')} 파티에서 빼고 훈련 보낼까요?',
              textAlign: TextAlign.center, style: const TextStyle(color: AppColors.text, fontSize: 14.5)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('그만둘래요')),
            TextButton(
                key: const Key('allyTrainPartyYes'),
                onPressed: () => Navigator.pop(d, true),
                child: const Text('훈련 보내기')),
          ],
        ),
      );
      if (ok != true || !context.mounted) return;
    }
    final ok = await c.startAllyTraining(a.id);
    if (!context.mounted) return;
    if (!ok) {
      showTopNotice(context, '지금은 맡길 수 없어요', icon: Icons.info_outline_rounded);
      return;
    }
    final line = TrainingRules.allyStartLines[c.allyTrainIds.length % TrainingRules.allyStartLines.length];
    showTopNotice(context, '가렌: $line');
  }
}

/// 동료 훈련 결과 창 (숫자 없이 · 오른 것이 있으면 반짝임)
Future<void> showAllyTrainResult(BuildContext context, AppController c, AllyTrainResult r) {
  final a = c.act3.ally(r.id);
  final lines = <String>[
    if (r.skill != null) '${josa(r.name, '이/가')} ‘${r.skill}’${josa(r.skill!, '을/를').substring(r.skill!.length)} 배워 왔어요!',
    if (r.stat != null) '${r.name}의 ${_statNames[r.stat!]}${josa(_statNames[r.stat!], '이/가').substring(_statNames[r.stat!].length)} 올랐어요!',
    r.levelUp ? '레벨이 올랐어요' : '조금 더 강해졌어요',
  ];
  final special = r.skill != null || r.stat != null;
  return showDialog<void>(
    context: context,
    builder: (d) => GameAlert(
      key: const Key('allyTrainResult'),
      title: Text('훈련을 마쳤어요', textAlign: TextAlign.center, style: AppText.title(19)),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        if (a != null)
          _Sparkle(on: special, child: AllyFace(look: c.allyLook(a), size: 72)),
        const SizedBox(height: 8),
        for (final (i, l) in lines.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: KText(l,
                key: Key('allyTrainLine_$i'),
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: i < lines.length - 1 ? AppColors.goldBright : AppColors.text,
                    fontSize: i < lines.length - 1 ? 16 : 14,
                    fontWeight: FontWeight.w800)),
          ),
      ]),
      actions: [
        TextButton(key: const Key('allyTrainOk'), onPressed: () => Navigator.pop(d), child: const Text('좋아요')),
      ],
    ),
  );
}

/// 반짝임 (세 번 반짝이고 멈춤)
class _Sparkle extends StatefulWidget {
  const _Sparkle({required this.on, required this.child});

  final bool on;
  final Widget child;

  @override
  State<_Sparkle> createState() => _SparkleState();
}

class _SparkleState extends State<_Sparkle> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  @override
  void initState() {
    super.initState();
    if (widget.on) _a.repeat(count: 3);
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.on) return widget.child;
    return AnimatedBuilder(
      animation: _a,
      builder: (_, child) {
        final t = 1 - (2 * _a.value - 1).abs();
        return Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
          Container(
            key: const Key('allyTrainSparkle'),
            width: 96,
            height: 96,
            decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [
              BoxShadow(color: AppColors.goldBright.withValues(alpha: 0.25 + 0.45 * t), blurRadius: 26, spreadRadius: 4),
            ]),
          ),
          child!,
          for (final (dx, dy, s) in const [(-44.0, -30.0, 16.0), (40.0, -36.0, 12.0), (46.0, 26.0, 14.0), (-40.0, 30.0, 10.0)])
            Positioned(
              left: 48 + dx - s / 2,
              top: 48 + dy - s / 2,
              child: Opacity(
                opacity: t,
                child: Icon(Icons.auto_awesome_rounded, size: s, color: AppColors.goldBright),
              ),
            ),
        ]);
      },
      child: widget.child,
    );
  }
}

class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
        decoration: BoxDecoration(color: const Color(0xAA0B0D26), borderRadius: BorderRadius.circular(10)),
        child: KText(text, style: const TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
      );
}
