part of '../ally_screens.dart';

/// 작은 테두리 광고 버튼 (▶ 그림 + 글)
class SmallAdButton extends StatelessWidget {
  const SmallAdButton({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 32),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: const Color(0x33000000),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.gold.withValues(alpha: 0.8)),
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            const GameGlyph(Glyph.ad, size: 14),
            const SizedBox(width: 4),
            Flexible(
              child: Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.goldBright, fontSize: 11, fontWeight: FontWeight.w800)),
            ),
          ]),
        ),
      );
}

/// 「새 동료」 창 — 「좋아요」 · 「바로 내보내기 · 금화 30」(한 번 더 누르기, 3초)
/// 내보낸 뒤 「○○을(를) 내보냈어요 · 금화 30」 + [한 장 더 쓰기] [닫기]
class RecruitResultDialog extends StatefulWidget {
  const RecruitResultDialog({super.key, required this.controller, required this.first});

  final AppController controller;
  final AllyData first;

  @override
  State<RecruitResultDialog> createState() => _RecruitResultDialogState();
}

class _RecruitResultDialogState extends State<RecruitResultDialog> {
  AppController get c => widget.controller;
  late AllyData _ally = widget.first;
  bool _arming = false;
  String? _released;
  Timer? _timer;
  bool _busy = false;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _arm() {
    _timer?.cancel();
    setState(() => _arming = true);
    _timer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _arming = false);
    });
  }

  Future<void> _release() async {
    if (_busy) return;
    if (!_arming) {
      _arm();
      return;
    }
    _timer?.cancel();
    _busy = true;
    final name = _ally.name;
    final ok = await c.releaseAlly(_ally.id);
    _busy = false;
    if (!mounted) return;
    if (!ok) {
      setState(() => _arming = false);
      showTopNotice(context, '지금은 내보낼 수 없어요', icon: Icons.info_outline_rounded);
      return;
    }
    setState(() {
      _arming = false;
      _released = name;
    });
  }

  Future<void> _again() async {
    if (_busy) return;
    if (c.rosterFull) {
      showTopNotice(context, '동료 자리가 꽉 찼어요 · 리안과 친해지면 늘어요', icon: Icons.info_outline_rounded);
      return;
    }
    _busy = true;
    final a = await c.recruit();
    _busy = false;
    if (!mounted) return;
    if (a == null) {
      showTopNotice(context, '모집권이 없어요', icon: Icons.info_outline_rounded);
      return;
    }
    setState(() {
      _ally = a;
      _released = null;
      _arming = false;
    });
  }

  Future<void> _ad() async {
    final ok = await c.adTicket();
    if (!mounted) return;
    if (!ok) {
      showTopNotice(context, '광고를 끝까지 보지 못해 모집권을 받지 못했어요', icon: Icons.info_outline_rounded);
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final a = _ally;
    final gone = _released;
    final Widget body;
    final List<Widget> buttons;
    if (gone == null) {
      body = Column(mainAxisSize: MainAxisSize.min, children: [
        StarBurst(
          key: ValueKey('burst_${a.id}'),
          star: c.allyStar(a) ?? 1,
          child: AllyFace(look: c.allyLook(a), size: (c.allyStar(a) ?? 1) >= 5 ? 76 : 64),
        ),
        const SizedBox(height: 8),
        AllyStars(star: c.allyStar(a), size: (c.allyStar(a) ?? 1) >= 5 ? 26 : 20),
        Text(a.name, style: AppText.title(20)),
        Text(c.allyJobName(a), style: const TextStyle(color: AppColors.textMuted, fontSize: 13)),
        const SizedBox(height: 6),
        _Stats(ally: a),
        const SizedBox(height: 4),
        _Traits(ally: a),
      ]);
      buttons = [
        GoldButton(key: const Key('recruitOk'), label: '좋아요', height: 46, onPressed: () => Navigator.pop(context)),
        const SizedBox(height: 8),
        GestureDetector(
          key: const Key('recruitRelease'),
          behavior: HitTestBehavior.opaque,
          onTap: _release,
          child: Container(
            constraints: const BoxConstraints(minHeight: 40),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              color: _arming ? const Color(0x33C0473C) : null,
              border: Border.all(
                  color: _arming ? const Color(0xFFE0574F) : AppColors.gold.withValues(alpha: 0.6),
                  width: _arming ? 2 : 1.2),
            ),
            child: Text(_arming ? '정말 내보낼까요? 한 번 더' : '바로 내보내기 · 금화 ${Act3Rules.releaseGold}',
                style: TextStyle(
                    color: _arming ? const Color(0xFFFF8A80) : AppColors.text,
                    fontSize: 13,
                    fontWeight: FontWeight.w800)),
          ),
        ),
      ];
    } else {
      final tickets = c.recruitTickets;
      body = KText('${josa(gone, '을/를')} 내보냈어요 · 금화 ${Act3Rules.releaseGold}',
          key: const Key('recruitReleased'),
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.text, fontSize: 15, fontWeight: FontWeight.w700));
      buttons = [
        if (tickets <= 0 && c.canAdTicket)
          AdButton(key: const Key('recruitAgainAd'), label: '광고 보고 1장', height: 44, onPressed: _ad)
        else
          Opacity(
            opacity: tickets > 0 ? 1 : 0.5,
            child: GoldButton(
              key: const Key('recruitAgain'),
              label: tickets > 0 ? '한 장 더 쓰기' : '모집권이 없어요',
              height: 44,
              onPressed: tickets > 0 ? _again : null,
            ),
          ),
        const SizedBox(height: 4),
        TextButton(
          key: const Key('recruitClose'),
          onPressed: () => Navigator.pop(context),
          child: const Text('닫기', style: TextStyle(color: AppColors.textMuted)),
        ),
      ];
    }
    return GameAlert(
      key: const Key('recruitResult'),
      title: Text(
          gone == null
              ? switch (c.allyStar(a) ?? 1) {
                  5 => '전설의 모험가!',
                  4 => '뛰어난 모험가!',
                  _ => '새 동료',
                }
              : '내보냈어요',
          style: AppText.name(size: 16, color: gone == null && (c.allyStar(a) ?? 1) >= 4 ? allyStarColor(c.allyStar(a)!) : AppColors.goldBright)),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        body,
        const SizedBox(height: 14),
        ...buttons,
      ]),
    );
  }
}

/// 동료 장비 칸 내구도 (작은 막대 · 숫자, 낮으면 빨강 · 0이면 「능력 절반」)
class AllyDurability extends StatelessWidget {
  const AllyDurability({super.key, required this.value});

  final int value;

  @override
  Widget build(BuildContext context) {
    final r = value / EquipmentRules.maxDurability;
    final color = value <= 0
        ? AppColors.danger
        : r < 0.3
            ? const Color(0xFFF0B04B)
            : const Color(0xFF7BE08A);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(3),
        child: LinearProgressIndicator(
          value: r.clamp(0, 1).toDouble(),
          minHeight: 4,
          color: color,
          backgroundColor: const Color(0x33FFFFFF),
        ),
      ),
      const SizedBox(height: 1),
      Text(value <= 0 ? '0 · 능력 절반' : '내구도 $value',
          maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: color, fontSize: 10.5)),
    ]);
  }
}

/// 동료 장비 고르기 한 줄 — 아이콘(더 좋으면 ▲) · 이름 · 「잘 맞아요」 · 비교 ↑ ↓
class AllyGearChoice extends StatelessWidget {
  const AllyGearChoice({
    super.key,
    required this.item,
    required this.lines,
    required this.better,
    required this.fits,
    required this.onTap,
  });

  final EquipItem item;
  final List<(bool, String)> lines;
  final bool better;
  final bool fits;
  final VoidCallback onTap;

  static const Color up = Color(0xFF6BD97A);
  static const Color down = Color(0xFFFF7B72);

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Stack(clipBehavior: Clip.none, children: [
              EquipIcon(base: item.base, grade: item.grade, size: 44),
              if (better)
                Positioned(
                  right: -4,
                  top: -4,
                  child: Container(
                    key: Key('allyGearUp_${item.uid}'),
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                    decoration: BoxDecoration(
                      color: up,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: AppColors.night, width: 1.2),
                    ),
                    child: const Text('▲',
                        style: TextStyle(color: AppColors.night, fontSize: 10, fontWeight: FontWeight.w900)),
                  ),
                ),
            ]),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Flexible(child: EquipName(item, size: 14)),
                  if (fits) ...[
                    const SizedBox(width: 6),
                    Text('잘 맞아요',
                        key: Key('allyGearFits_${item.uid}'),
                        style:
                            const TextStyle(color: AppColors.goldBright, fontSize: 11.5, fontWeight: FontWeight.w800)),
                  ],
                ]),
                const SizedBox(height: 2),
                if (lines.isEmpty)
                  Text('지금 입은 것과 같아요',
                      key: Key('allyGearSame_${item.uid}'),
                      style: const TextStyle(color: AppColors.textMuted, fontSize: 12))
                else
                  Wrap(spacing: 8, runSpacing: 1, children: [
                    for (final (u, t) in lines)
                      Text('${u ? '↑' : '↓'} $t',
                          style: TextStyle(color: u ? up : down, fontSize: 12, fontWeight: FontWeight.w700)),
                  ]),
              ]),
            ),
          ]),
        ),
      );
}
