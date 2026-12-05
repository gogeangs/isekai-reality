import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../theme/app_colors.dart';
import '../../theme/ornaments.dart';
import '../village/board_parchment.dart' show EqualHeightRow;

/// 묶음 97 #490: 재료 한 가지 (작은 아이콘 + 「가진 / 필요」, 모자라면 빨강)
class CraftNeed {
  const CraftNeed(this.icon, this.have, this.need);

  final Widget icon;
  final int have;
  final int need;

  bool get short => have < need;
}

/// 묶음 97 #490 · #491: 가공 · 변환 격자 칸 — 큰 아이콘 · 이름(두 줄까지) · 「가진 ○」 ·
/// 재료 「가진 / 필요」 · 금화 · (시간) · 아래 작은 버튼. 지금 할 수 있으면 금테, 아니면 흐리게
class CraftCell extends StatelessWidget {
  const CraftCell({
    super.key,
    required this.icon,
    required this.name,
    this.button,
    this.have,
    this.needs = const [],
    this.gold = 0,
    this.time,
    this.ready = false,
    this.focused = false,
    this.onTap,
    this.onDisabledTap,
    this.onTapAt,
    this.onDisabledTapAt,
    this.extra,
  });

  final Widget icon;
  final String name;
  final int? have;
  final List<CraftNeed> needs;
  final int gold;
  final String? time;
  /// 아래 작은 버튼 (null 이면 버튼 없이 칸 전체를 누름 — [PickCell])
  final String? button;

  /// 지금 할 수 있는지 (금테 · 버튼 켜짐)
  final bool ready;

  /// 강화 탭에서 왔을 때 그 칸 (#395)
  final bool focused;
  final VoidCallback? onTap;

  /// 흐린 버튼을 눌렀을 때 (이유 알림)
  final VoidCallback? onDisabledTap;

  /// 묶음 101 #528: 누른 칸을 함께 받는 쪽 (칸에서 재료가 날아가고 · 이유는 칸 근처에)
  final void Function(BuildContext cell)? onTapAt;
  final void Function(BuildContext cell)? onDisabledTapAt;

  /// 이름 아래 작은 한 줄 (예: 「좋음 · 최상은 마석도」)
  final String? extra;

  static const Color short = Color(0xFFFF7B72);

  @override
  Widget build(BuildContext context) {
    final gold0 = AppColors.goldBright;
    return Opacity(
      opacity: ready || focused ? 1 : 0.62,
      child: Container(
        padding: const EdgeInsets.fromLTRB(6, 8, 6, 6),
        decoration: BoxDecoration(
          color: focused ? const Color(0x33E9C46A) : const Color(0xE61A1D44),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
              color: focused
                  ? gold0
                  : ready
                      ? AppColors.gold
                      : const Color(0xFF3E4475),
              width: focused
                  ? 2.2
                  : ready
                      ? 1.5
                      : 1),
        ),
        // 버튼은 칸 아래 끝 (줄마다 같은 높이 — 위 내용 · 아래 버튼으로 나눔)
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                Center(child: SizedBox(width: 44, height: 44, child: icon)),
                const SizedBox(height: 4),
                Text(name,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style:
                        const TextStyle(color: AppColors.text, fontSize: 12, fontWeight: FontWeight.w800, height: 1.2)),
                if (have != null)
                  Text('가진 ${comma(have!)}',
                      textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textMuted, fontSize: 10.5)),
                if (extra != null)
                  Text(extra!,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      style: const TextStyle(color: AppColors.textMuted, fontSize: 10, height: 1.2)),
                const SizedBox(height: 4),
                for (final n in needs)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 1),
                    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      SizedBox(width: 18, height: 18, child: n.icon),
                      const SizedBox(width: 3),
                      Flexible(
                        child: Text('${comma(n.have)} / ${comma(n.need)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: n.short ? short : AppColors.text, fontSize: 11, fontWeight: FontWeight.w700)),
                      ),
                    ]),
                  ),
                if (gold > 0 || time != null)
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    if (gold > 0) ...[
                      Image.asset('assets/images/icon_gold.webp',
                          width: 14,
                          height: 14,
                          errorBuilder: (_, __, ___) =>
                              const Icon(Icons.monetization_on_rounded, size: 13, color: AppColors.goldBright)),
                      const SizedBox(width: 2),
                      Text(comma(gold), style: const TextStyle(color: AppColors.text, fontSize: 11)),
                    ],
                    if (time != null) ...[
                      if (gold > 0) const SizedBox(width: 6),
                      const Icon(Icons.schedule_rounded, size: 12, color: AppColors.textMuted),
                      const SizedBox(width: 2),
                      Flexible(
                        child: Text(time!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: AppColors.textMuted, fontSize: 10.5)),
                      ),
                    ],
                  ]),
              ]),
              if (button != null) ...[
                const SizedBox(height: 6),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: ready
                      ? null
                      : onDisabledTapAt != null
                          ? () => onDisabledTapAt!(context)
                          : onDisabledTap,
                  child: AbsorbPointer(
                    absorbing: !ready,
                    child: GoldButton(
                        label: button!,
                        height: 32,
                        fontSize: 12.5,
                        onPressed: !ready
                            ? null
                            : onTapAt != null
                                ? () => onTapAt!(context)
                                : onTap),
                  ),
                ),
              ],
            ]),
      ),
    );
  }
}

/// 묶음 98 #506: 「고르는」 칸 — 버튼 없이 칸 전체를 누르면 고름. 누르면 잠깐 금테로 빛나고 [onTap]
class PickCell extends StatefulWidget {
  const PickCell({
    super.key,
    required this.icon,
    required this.name,
    this.have,
    this.needs = const [],
    this.gold = 0,
    this.time,
    this.ready = true,
    this.extra,
    required this.onTap,
    this.onDisabledTap,
    this.onDisabledTapAt,
  });

  final Widget icon;
  final String name;
  final int? have;
  final List<CraftNeed> needs;
  final int gold;
  final String? time;
  final bool ready;
  final String? extra;
  final VoidCallback onTap;
  final VoidCallback? onDisabledTap;

  /// 묶음 101 #528: 이유를 칸 근처에
  final void Function(BuildContext cell)? onDisabledTapAt;

  @override
  State<PickCell> createState() => _PickCellState();
}

class _PickCellState extends State<PickCell> {
  bool _flash = false;

  Future<void> _tap() async {
    if (!widget.ready) {
      if (widget.onDisabledTapAt != null) {
        widget.onDisabledTapAt!(context);
      } else {
        widget.onDisabledTap?.call();
      }
      return;
    }
    if (_flash) return;
    setState(() => _flash = true);
    await Future<void>.delayed(const Duration(milliseconds: 160));
    if (!mounted) return;
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _tap,
        child: CraftCell(
          icon: widget.icon,
          name: widget.name,
          have: widget.have,
          needs: widget.needs,
          gold: widget.gold,
          time: widget.time,
          ready: widget.ready,
          focused: _flash,
          extra: widget.extra,
        ),
      );
}

/// 3열 격자 (줄마다 같은 높이)
class CraftGrid extends StatelessWidget {
  const CraftGrid({super.key, required this.cells, this.columns = 3, this.gap = 8});

  final List<Widget> cells;
  final int columns;
  final double gap;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var r = 0; r * columns < cells.length; r++) ...[
          if (r > 0) SizedBox(height: gap),
          EqualHeightRow(gap: gap, children: [
            for (var k = 0; k < columns; k++)
              r * columns + k < cells.length ? cells[r * columns + k] : const SizedBox.shrink(),
          ]),
        ],
      ]);
}
