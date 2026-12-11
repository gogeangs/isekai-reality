part of '../smithy_screen.dart';

Widget _ic(String name, [double size = 16]) => GameIcon(name,
    size: size,
    fallback: name == 'gold'
        ? Icons.monetization_on_rounded
        : Icons.diamond_rounded);

/// 대장간 색 (#593 6번): 고른 것 금색 바탕 + 짙은 갈색 글자 · 안 고른 것 남색 바탕 + 밝은 글자 + 금테
const _navy = Color(0xF0161A44);
const _ink = Color(0xFF3A2410);
const _short = Color(0xFFFF8A80);

/// 제목 오른쪽 마석 · 금화
class _WalletLine extends StatelessWidget {
  const _WalletLine({required this.manaStones, required this.gold});

  final int manaStones;
  final int gold;

  @override
  Widget build(BuildContext context) {
    Widget one(String icon, int n, Key key) => Row(
          key: key,
          mainAxisSize: MainAxisSize.min,
          children: [
            _ic(icon, 18),
            const SizedBox(width: 3),
            Text(comma(n),
                style: const TextStyle(color: AppColors.text, fontSize: 13, fontWeight: FontWeight.w800)),
          ],
        );
    return Row(
      key: const Key('smithyWallet'),
      mainAxisSize: MainAxisSize.min,
      children: [
        one('mana_stone', manaStones, const Key('wallet_mana')),
        const SizedBox(width: 10),
        one('gold', gold, const Key('wallet_gold')),
      ],
    );
  }
}

/// 첫 화면 칸: 아이콘 크게(왼쪽 위) · 이름 · 아래 한 줄 설명 (가운데)
class _HubCell extends StatelessWidget {
  const _HubCell({super.key, required this.fn, required this.height, required this.onTap, this.badge});

  final SmithyFn fn;
  final double height;
  final VoidCallback onTap;
  final String? badge;

  /// 숫자 없는 빨간 점 알림
  static const dot = '•';

  @override
  Widget build(BuildContext context) {
    final icon = math.max(72.0, height * 0.64);
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: height,
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 6),
        decoration: BoxDecoration(
          color: _navy,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.gold.withValues(alpha: 0.75), width: 1.4),
          boxShadow: const [BoxShadow(color: Color(0x66000000), offset: Offset(0, 3), blurRadius: 4)],
        ),
        child: Stack(clipBehavior: Clip.none, children: [
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(
              child: Row(children: [
                Image.asset(fn.icon,
                    width: icon,
                    height: icon,
                    errorBuilder: (_, __, ___) =>
                        Icon(Icons.construction_rounded, size: icon * 0.6, color: AppColors.goldBright)),
                const SizedBox(width: 2),
                // #600 칸 이름은 본문 글꼴 굵게 · 흰 글자 16 (조합 직업 칸과 같게)
                Expanded(child: Text(fn.label, maxLines: 1, style: AppText.name(size: 16))),
              ]),
            ),
            Text(fn.line,
                key: Key('smithyCellLine_${fn.name}'),
                maxLines: 1,
                textAlign: TextAlign.center,
                style: AppText.desc(size: 12)),
          ]),
          if (badge == dot)
            Positioned(
              right: 0,
              top: 4,
              child: Container(
                key: Key('smithyBadge_${fn.name}'),
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  color: const Color(0xFFE0453A),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 1.4),
                ),
              ),
            )
          else if (badge != null)
            Positioned(
              right: -2,
              top: 2,
              child: Container(
                key: Key('smithyBadge_${fn.name}'),
                constraints: const BoxConstraints(minWidth: 24),
                height: 24,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: badge == '!' ? const Color(0xFFE0453A) : const Color(0xFFE0574F),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white, width: 1.4),
                ),
                child: Text(badge!, style: AppText.badge(size: 13)),
              ),
            ),
        ]),
      ),
    );
  }
}

/// 첫 화면 맨 아래 긴 「분해」 칸
class _SalvageCell extends StatelessWidget {
  const _SalvageCell({super.key, required this.height, required this.onTap});

  final double height;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          height: height,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: _navy,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.gold.withValues(alpha: 0.75), width: 1.4),
            boxShadow: const [BoxShadow(color: Color(0x66000000), offset: Offset(0, 3), blurRadius: 4)],
          ),
          child: Row(children: [
            Image.asset(SmithyFn.salvage.icon,
                width: height - 8,
                height: height - 8,
                errorBuilder: (_, __, ___) =>
                    const Icon(Icons.recycling_rounded, size: 32, color: AppColors.goldBright)),
            const SizedBox(width: 8),
            Text('분해', style: AppText.name(size: 16)),
            const SizedBox(width: 10),
            Expanded(child: Text('안 쓰는 장비를 재료로', maxLines: 1, style: AppText.desc(size: 12))),
            const Icon(Icons.chevron_right_rounded, color: AppColors.goldBright),
          ]),
        ),
      );
}

/// 칩 (높이 40 · 글자 15) — 고른 것 금색 바탕 · 짙은 갈색 글자
class _Chip extends StatelessWidget {
  const _Chip({super.key, required this.label, required this.selected, required this.onTap, this.enabled = true});

  final String label;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Opacity(
        opacity: enabled ? 1 : 0.4,
        child: GestureDetector(
          onTap: enabled ? onTap : null,
          behavior: HitTestBehavior.opaque,
          child: Container(
            height: 44,
            alignment: Alignment.center,
            child: Container(
              height: 40,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                gradient: selected ? kGoldGradient : null,
                color: selected ? null : _navy,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: selected ? AppColors.goldBright : AppColors.gold.withValues(alpha: 0.75)),
              ),
              child: Text(label,
                  maxLines: 1,
                  style: TextStyle(
                      color: selected ? _ink : AppColors.text, fontSize: 15, fontWeight: FontWeight.w800)),
            ),
          ),
        ),
      );
}

/// 대장간 단추 — 금색 (아래 그림자) · 못 누르면 회색. 글자는 줄이지 않는다
class _SmButton extends StatelessWidget {
  const _SmButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.height = 46,
    this.fontSize = 17,
    this.sub,
  });

  final String label;
  final VoidCallback? onPressed;
  final double height;
  final double fontSize;
  static const double minWidth = 76;

  /// 아래 작은 글 (「실패할 수 있어요」 등)
  final String? sub;

  @override
  Widget build(BuildContext context) {
    final gold = onPressed != null;
    return GestureDetector(
      onTap: onPressed,
      behavior: HitTestBehavior.opaque,
      child: Container(
        constraints: BoxConstraints(minHeight: height, minWidth: minWidth),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: gold ? kGoldGradient : null,
          color: gold ? null : const Color(0xFF3A3D52),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: gold ? AppColors.goldBright : const Color(0xFF5A5E78)),
          boxShadow: gold
              ? const [BoxShadow(color: Color(0xFF7A4E10), offset: Offset(0, 3)), BoxShadow(color: Color(0x55000000), offset: Offset(0, 5), blurRadius: 4)]
              : null,
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(label,
              maxLines: 1,
              softWrap: false,
              style: TextStyle(
                  color: gold ? _ink : const Color(0xFFB4B7C8), fontSize: fontSize, fontWeight: FontWeight.w900)),
          if (sub != null)
            Text(sub!,
                maxLines: 1,
                style: TextStyle(
                    color: gold ? _ink.withValues(alpha: 0.85) : const Color(0xFFB4B7C8),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700)),
        ]),
      ),
    );
  }
}

/// 한 줄 카드 (남색 바탕 · 금테). [dim]: 테두리 · 그림을 흐리게 · [picked]: 고른 카드 금테 굵게
class _LineCard extends StatelessWidget {
  const _LineCard({super.key, required this.child, this.dim = false, this.picked = false, this.onTap});

  final Widget child;
  final bool dim;
  final bool picked;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
          decoration: BoxDecoration(
            color: picked ? const Color(0xF0342A14) : _navy,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
                color: picked
                    ? AppColors.goldBright
                    : AppColors.gold.withValues(alpha: dim ? 0.28 : 0.7),
                width: picked ? 2.2 : 1.2),
          ),
          child: child,
        ),
      );
}

/// 드는 것 칩 — 넉넉하면 필요한 수만, 모자라면 빨갛게 「가진 수/필요한 수」
class _NeedChip extends StatelessWidget {
  const _NeedChip({super.key, required this.icon, required this.name, required this.have, required this.need, this.onTap});

  final Widget icon;
  final String name;
  final int have;
  final int need;

  /// 모자랄 때 누르면 (가공 화면으로 · 얻는 곳 알림)
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final short = have < need;
    final chip = Container(
      padding: const EdgeInsets.fromLTRB(3, 2, 8, 2),
      decoration: BoxDecoration(
        color: short ? const Color(0x44E57373) : const Color(0x33101333),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: short ? const Color(0xFFE57373) : const Color(0x55F2C14E)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(width: 18, height: 18, child: icon),
        const SizedBox(width: 3),
        // 좁으면 줄을 바꿈 (글자를 줄이지 않음)
        Flexible(
          child: Text(short ? '$name ${comma(have)}/${comma(need)}' : '$name ${comma(need)}',
              style: TextStyle(
                  color: short ? const Color(0xFFFFB4B4) : AppColors.text, fontSize: 12.5, fontWeight: FontWeight.w700)),
        ),
      ]),
    );
    if (!short || onTap == null) return chip;
    return GestureDetector(onTap: onTap, behavior: HitTestBehavior.opaque, child: chip);
  }
}

class _GroupLabel extends StatelessWidget {
  const _GroupLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 0, 6),
        child: Text(text, style: AppText.group(size: 15, color: AppColors.goldBright)),
      );
}

class _Empty extends StatelessWidget {
  const _Empty(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => OrnatePanel(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Text(text, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textMuted)),
        ),
      );
}

/// 드는 재료 칸 (제작 확인 창 · 모자란 칸은 빨갛게)
class _NeedWrap extends StatelessWidget {
  const _NeedWrap({required this.info, required this.controller, this.rare});

  final EquipBaseInfo info;
  final AppController controller;
  final MaterialId? rare;

  @override
  Widget build(BuildContext context) {
    final p = controller.player;
    final recipe = {...info.recipe};
    if (rare != null) recipe[rare!] = (recipe[rare!] ?? 0) + 1;
    return Wrap(spacing: 6, runSpacing: 6, children: [
      for (final e in recipe.entries)
        _NeedChip(
            icon: MaterialIcon(e.key, size: 18),
            name: Materials.needName(e.key),
            have: p.materialCount(e.key),
            need: e.value),
      if (info.manaStones > 0)
        _NeedChip(icon: _ic('mana_stone', 18), name: '마석', have: p.manaStones, need: info.manaStones),
      if (info.gold > 0) _NeedChip(icon: _ic('gold', 18), name: '금화', have: p.gold, need: info.gold),
    ]);
  }
}

/// 첫 채집 도구 (Lv.5, 무료)
class _FirstToolPanel extends StatelessWidget {
  const _FirstToolPanel({required this.onMake});

  final VoidCallback onMake;

  @override
  Widget build(BuildContext context) => OrnatePanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('첫 채집 도구', style: AppText.title(17)),
            const SizedBox(height: 4),
            const KText('낫·곡괭이·도끼·낚싯대·붓을 한 벌 만들어요. 처음 한 번은 무료예요.',
                style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
            const SizedBox(height: 10),
            _SmButton(
              key: const Key('firstToolMake'),
              label: '제작 (무료)',
              height: 56,
              fontSize: 18,
              onPressed: onMake,
            ),
          ],
        ),
      );
}

/// 만든 장비 창 (캡처에서도 씀)
Future<void> showEquipMade(BuildContext context, AppController c, EquipItem item) => showDialog<void>(
      context: context,
      builder: (d) => GameAlert(
        title: KText('${EquipmentRules.gradeLabel(item.grade)} 등급!',
            textAlign: TextAlign.center, style: AppText.title(22, color: equipGradeColor(item.grade))),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          EquipIcon(base: item.base, grade: item.grade, size: 96),
          const SizedBox(height: 10),
          EquipName(item, size: 18),
          const SizedBox(height: 4),
          ItemStats(item, fontSize: 14),
          const SizedBox(height: 6),
          const KText('가방에서 입을 수 있어요.', style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
        ]),
        actions: [
          // 작은 금테 버튼 → 「입었어요 ✓」
          EquipNowButton(
              key: const Key('smithyEquipNow'),
              controller: c,
              item: item,
              // 대장간 안내 중이면 입은 뒤 창을 닫아 다음 단계(무기 칸 빛남)로
              onEquipped: () {
                if (c.pendingFeatureIntro == Feature.smithy && d.mounted) Navigator.of(d).pop();
              }),
          TextButton(
            onPressed: () => Navigator.of(d).pop(),
            child: const Text('닫기'),
          ),
        ],
      ),
    );

/// 대장간 가공 판 위의 화로 (증류기 · 변환 제단 판과 같은 크기).
/// 가공이 도는 동안 불이 살짝 밝아짐 (가마솥 반짝과 같은 정도)
class ForgeStage extends StatefulWidget {
  const ForgeStage({super.key, required this.controller});

  final AppController controller;

  @override
  State<ForgeStage> createState() => _ForgeStageState();
}

class _ForgeStageState extends State<ForgeStage> with SingleTickerProviderStateMixin {
  late final AnimationController _a =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));

  bool get _busy => widget.controller.processJob(true) != null;

  void _sync() {
    if (!mounted) return;
    if (_busy) {
      if (!_a.isAnimating) _a.repeat(reverse: true);
    } else if (_a.isAnimating || _a.value != 0) {
      _a.stop();
      _a.value = 0;
    }
    setState(() {});
  }

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_sync);
    WidgetsBinding.instance.addPostFrameCallback((_) => _sync());
  }

  @override
  void dispose() {
    widget.controller.removeListener(_sync);
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = math.min(MediaQuery.sizeOf(context).width * 0.54, 230.0);
    return Center(
      child: SizedBox(
        key: const Key('benchArt_smithy_forge'),
        width: size,
        height: size,
        child: AnimatedBuilder(
          animation: _a,
          builder: (context, child) {
            final glow = _busy ? 0.25 + 0.30 * Curves.easeInOut.transform(_a.value) : 0.0;
            return Stack(alignment: Alignment.center, children: [
              if (glow > 0)
                Positioned.fill(
                  child: DecoratedBox(
                    key: const Key('forgeGlow'),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        center: const Alignment(0, 0.25),
                        radius: 0.55,
                        colors: [
                          const Color(0xFFFF9A3C).withValues(alpha: glow),
                          const Color(0xFFFF6A1A).withValues(alpha: glow * 0.4),
                          const Color(0x00FF6A1A),
                        ],
                      ),
                    ),
                  ),
                ),
              child!,
            ]);
          },
          child: Image.asset(
            'assets/images/smithy_forge.webp',
            width: size,
            height: size,
            errorBuilder: (_, __, ___) =>
                Icon(Icons.local_fire_department_rounded, size: size * 0.5, color: AppColors.goldBright),
          ),
        ),
      ),
    );
  }
}
