part of '../bag_tab.dart';

/// ① 머리 줄 오른쪽 마석 · 금화 작은 칩
class _WalletChips extends StatelessWidget {
  const _WalletChips({required this.manaStones, required this.gold});

  final int manaStones;
  final int gold;

  Widget _chip(Key key, String icon, int n) => Container(
        key: key,
        padding: const EdgeInsets.fromLTRB(3, 2, 9, 2),
        decoration: BoxDecoration(
          color: const Color(0xE615133A),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.gold.withValues(alpha: 0.45)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          GameIcon(icon, size: 20),
          const SizedBox(width: 3),
          Text(comma(n), style: const TextStyle(color: AppColors.text, fontSize: 12.5, fontWeight: FontWeight.w800)),
        ]),
      );

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        _chip(const Key('bagManaChip'), 'mana_stone', manaStones),
        const SizedBox(width: 5),
        _chip(const Key('bagGoldChip'), 'gold', gold),
      ]);
}

/// ③ 도구 · 보물 띠 버튼
class _StripButton extends StatelessWidget {
  const _StripButton({super.key, required this.on, required this.icon, required this.title, required this.onTap, this.dots});

  final bool on;
  final String icon;
  final String title;
  final VoidCallback onTap;

  /// 도구 내구도 (0~1, 거의 닳으면 빨강)
  final List<double>? dots;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          padding: const EdgeInsets.fromLTRB(6, 5, 8, 5),
          decoration: BoxDecoration(
            color: const Color(0xFF1F1C40),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: on ? AppColors.goldBright : const Color(0xFF3A3468), width: 1.5),
          ),
          child: Row(children: [
            Image.asset(icon, width: 26, height: 26, errorBuilder: (_, __, ___) => const SizedBox(width: 26)),
            const SizedBox(width: 6),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(title, style: const TextStyle(color: AppColors.text, fontSize: 12, fontWeight: FontWeight.w800)),
                if (dots != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Row(children: [
                      for (final d in dots!)
                        Container(
                          width: 6,
                          height: 6,
                          margin: const EdgeInsets.only(right: 2),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: d < 0.25 ? const Color(0xFFEF6B62) : const Color(0xFF6BD97A),
                          ),
                        ),
                    ]),
                  ),
              ]),
            ),
            Icon(on ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: 18, color: AppColors.textMuted),
          ]),
        ),
      );
}

/// ③ 도구 펼침: 도구마다 막대 · ○/○
class _ToolList extends StatelessWidget {
  const _ToolList({required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Container(
      key: const Key('bagToolList'),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: BoxDecoration(
        color: const Color(0xFF26224D),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF3A3468)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('채집 도구', style: AppText.title(13, color: AppColors.goldBright)),
        const SizedBox(height: 4),
        for (final t in HarvestTool.values)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(children: [
              Image.asset('assets/images/tool_${t.name}_${c.toolTier(t).name}.webp',
                  key: Key('bagTool_${t.name}'),
                  width: 24,
                  height: 24,
                  errorBuilder: (_, __, ___) => const SizedBox(width: 24)),
              const SizedBox(width: 6),
              Expanded(
                flex: 5,
                child: Text('${c.toolTier(t).label} ${HarvestRules.toolName(t)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: AppColors.text, fontSize: 12)),
              ),
              Expanded(
                flex: 4,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: c.toolMaxOf(t) <= 0 ? 0 : (c.toolDurability(t) / c.toolMaxOf(t)).clamp(0.0, 1.0),
                    minHeight: 6,
                    backgroundColor: const Color(0xFF0E0C22),
                    valueColor: AlwaysStoppedAnimation(c.toolMaxOf(t) > 0 && c.toolDurability(t) / c.toolMaxOf(t) < 0.25
                        ? const Color(0xFFEF6B62)
                        : const Color(0xFF6BD97A)),
                  ),
                ),
              ),
              SizedBox(
                width: 48,
                child: Text('${c.toolDurability(t)}/${c.toolMaxOf(t)}',
                    textAlign: TextAlign.right,
                    style: TextStyle(
                        color: c.toolDurability(t) > 0 ? AppColors.textMuted : AppColors.danger, fontSize: 11)),
              ),
            ]),
          ),
      ]),
    );
  }
}

/// 작은 테 버튼 (탭 · 골라서 버리기)
class _MiniButton extends StatelessWidget {
  const _MiniButton({super.key, required this.label, required this.on, this.onTap, this.tab = false});

  final String label;
  final bool on;
  final bool tab;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: tab ? 11 : 9, vertical: tab ? 5 : 3),
          decoration: BoxDecoration(
            color: on ? AppColors.gold : (tab ? const Color(0xFF1D1A40) : Colors.transparent),
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: tab && !on ? const Color(0xFF3A3468) : AppColors.gold, width: 1.2),
          ),
          child: Text(label,
              style: TextStyle(
                  color: on ? AppColors.night : (tab ? AppColors.text : AppColors.goldBright),
                  fontSize: tab ? 12.5 : 11.5,
                  fontWeight: FontWeight.w800)),
        ),
      );
}

/// 칸 아래 표시 뜻 한 줄
class _MarkLegend extends StatelessWidget {
  const _MarkLegend();

  Widget _b(String t, Color bg, {Color fg = AppColors.night}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(6)),
        child: Text(t, style: TextStyle(color: fg, fontSize: 9.5, fontWeight: FontWeight.w900)),
      );

  @override
  Widget build(BuildContext context) {
    const st = TextStyle(color: AppColors.textMuted, fontSize: 10.5);
    return Wrap(key: const Key('bagLegend'), spacing: 8, runSpacing: 2, children: [
      Row(mainAxisSize: MainAxisSize.min, children: [_b('▲', kMarkUp), const Text(' 입은 것보다 좋음', style: st)]),
      Row(mainAxisSize: MainAxisSize.min, children: [_b('▼', kMarkDown, fg: Colors.white), const Text(' 나쁨', style: st)]),
      Row(mainAxisSize: MainAxisSize.min, children: [_b('⇄', kMarkMix), const Text(' 섞임', style: st)]),
      Row(mainAxisSize: MainAxisSize.min, children: [_b('새', kMarkUp), const Text(' 빈 부위', style: st)]),
      Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 7, height: 7, decoration: const BoxDecoration(shape: BoxShape.circle, color: kNewDot)),
        const Text(' 새로 얻음', style: st),
      ]),
    ]);
  }
}

const Color kMarkUp = Color(0xFF6BD97A);
const Color kMarkDown = Color(0xFFEF6B62);
const Color kMarkMix = Color(0xFFF2C94C);
const Color kNewDot = Color(0xFFFF8A3D);

/// 튜토리얼에서 볼 곳이 은은하게 반짝 (묶음 18 #148)
class TutorialGlow extends StatefulWidget {
  const TutorialGlow({super.key, required this.on, required this.child});

  final bool on;
  final Widget child;

  @override
  State<TutorialGlow> createState() => _TutorialGlowState();
}

class _TutorialGlowState extends State<TutorialGlow>
    with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1100));

  @override
  void initState() {
    super.initState();
    if (widget.on) _a.repeat(reverse: true, count: 8);
  }

  @override
  void didUpdateWidget(TutorialGlow old) {
    super.didUpdateWidget(old);
    if (widget.on && !old.on) _a.repeat(reverse: true, count: 8);
    if (!widget.on && _a.isAnimating) _a.stop();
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
      child: widget.child,
      builder: (context, child) => DecoratedBox(
        key: const Key('tutorialGlow'),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
                color: AppColors.goldBright
                    .withValues(alpha: 0.35 + 0.45 * _a.value),
                blurRadius: 10 + 10 * _a.value),
          ],
        ),
        child: child,
      ),
    );
  }
}

/// 버리기 버튼 (금테·어두운 바탕 + 휴지통, [danger] 면 붉은 테두리)
class _DiscardButton extends StatelessWidget {
  const _DiscardButton(
      {super.key,
      required this.label,
      required this.onPressed,
      this.danger = false,
      this.icon = Icons.delete_outline_rounded});

  final String label;
  final VoidCallback onPressed;
  final bool danger;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final edge = danger ? const Color(0xFFC0473C) : AppColors.gold;
    return Material(
      color: const Color(0xFF1B1E4C),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: edge, width: 1.4),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon,
                size: 18, color: danger ? const Color(0xFFE07A6E) : AppColors.goldBright),
            const SizedBox(width: 4),
            Flexible(
              child: Text(label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      color: danger ? const Color(0xFFF0A79C) : AppColors.text,
                      fontSize: 14,
                      fontWeight: FontWeight.w700)),
            ),
          ]),
        ),
      ),
    );
  }
}


/// 묶음 45 #232 · 81 #378: 가방 「보물」 펼침 — 가지고만 있으면 효과 (팔기·거래·버리기 안 됨)
class PreciousPanel extends StatelessWidget {
  const PreciousPanel({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final items = controller.ownedRelics;
    return Container(
      key: const Key('preciousPanel'),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: BoxDecoration(
        color: const Color(0xFF26224D),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF3A3468)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Text('보물', style: AppText.title(13, color: AppColors.goldBright)),
            const SizedBox(width: 6),
            const Text('가지고만 있으면 효과',
                style: TextStyle(color: AppColors.textMuted, fontSize: 11)),
          ]),
          const SizedBox(height: 4),
          for (final r in items)
            GestureDetector(
              key: Key(r.stages.isEmpty ? 'precious_${r.asset}' : 'precious_${r.npc.name}'),
              behavior: HitTestBehavior.opaque,
              onTap: () => showDialog<void>(
                context: context,
                builder: (d) => GameAlert(
                  title: Text(r.name, style: AppText.title(18)),
                  content: Column(mainAxisSize: MainAxisSize.min, children: [
                    Image.asset('assets/images/${r.asset}.webp',
                        height: 96, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
                    const SizedBox(height: 8),
                    KText(r.text,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: AppColors.text, fontSize: 14, height: 1.4)),
                    const SizedBox(height: 6),
                    const KText('가지고 있으면 효과가 있어요. 팔거나 버릴 수 없어요.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
                  ]),
                  actions: [
                    TextButton(onPressed: () => Navigator.of(d).pop(), child: const Text('닫기')),
                  ],
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: const Color(0xCC1A1238),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFA06EE6)),
                    ),
                    padding: const EdgeInsets.all(3),
                    child: Image.asset('assets/images/${r.asset}.webp',
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) =>
                            const Icon(Icons.card_giftcard_rounded, color: AppColors.goldBright, size: 20)),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(r.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: AppColors.text, fontSize: 12.5, fontWeight: FontWeight.w800)),
                      Text(r.text,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: AppColors.textMuted, fontSize: 11)),
                    ]),
                  ),
                ]),
              ),
            ),
        ],
      ),
    );
  }
}

/// 묶음 81 #377: 「지금 입은 ○○와 비교」 + 초록 ↑ / 빨강 ↓ (입은 게 없으면 「이 부위는 비어 있어요」)
class EquipCompareBox extends StatelessWidget {
  const EquipCompareBox({super.key, required this.item, required this.worn});

  final EquipItem item;
  final EquipItem? worn;

  @override
  Widget build(BuildContext context) {
    final w = worn;
    if (w != null && w.uid == item.uid) return const SizedBox.shrink();
    final lines = w == null ? const <(bool, String)>[] : EquipmentRules.compareItems(item, w);
    return Container(
      key: const Key('equipCompare'),
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
      decoration: BoxDecoration(color: const Color(0xFF15133A), borderRadius: BorderRadius.circular(10)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (w == null)
          const Text('이 부위는 비어 있어요 · 입으면 바로 좋아져요',
              key: Key('equipCompareEmpty'),
              style: TextStyle(color: kMarkUp, fontSize: 12.5, fontWeight: FontWeight.w700))
        else ...[
          Text('지금 입은 ${josa(w.name, '와/과')} 비교',
              style: const TextStyle(color: AppColors.textMuted, fontSize: 11.5)),
          if (lines.isEmpty)
            const Text('같아요', style: TextStyle(color: AppColors.text, fontSize: 12.5))
          else
            for (final (up, t) in lines)
              Text('${up ? '↑' : '↓'} $t',
                  style: TextStyle(color: up ? kMarkUp : kMarkDown, fontSize: 12.5, fontWeight: FontWeight.w700)),
        ],
      ]),
    );
  }
}
