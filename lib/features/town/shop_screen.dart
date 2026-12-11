import '../village/npc_header.dart';
import '../../theme/game_sheet.dart';
import 'package:flutter/material.dart';

import '../../app_controller.dart';
import '../../core/format.dart';
import '../../core/rules/rules.dart';
import '../../theme/app_colors.dart';
import '../../theme/ornaments.dart';
import '../village/board_parchment.dart' show EqualHeightRow;
import 'bag_sheet.dart';
import 'material_view.dart';
import 'sell_sheet.dart';
import '../../theme/top_notice.dart';
import '../../data/sound/bgm.dart';
import '../jobs/job_skill_bar.dart';

/// 사기 탭 묶음
enum ShopGroup { potion, travel, material }

extension ShopGroupInfo on ShopGroup {
  String get label => switch (this) {
        ShopGroup.potion => '물약',
        ShopGroup.travel => '여행 도구',
        ShopGroup.material => '재료',
      };

  static ShopGroup of(ShopItem item) => switch (item) {
        ShopItem.healSmall ||
        ShopItem.heal ||
        ShopItem.manaSmall ||
        ShopItem.mana ||
        ShopItem.jobManaSmall ||
        ShopItem.jobMana ||
        ShopItem.bulssiPotion =>
          ShopGroup.potion,
        ShopItem.ironShard ||
        ShopItem.twig ||
        ShopItem.herb ||
        ShopItem.herbSeed ||
        ShopItem.hardWood ||
        ShopItem.tannedLeather ||
        ShopItem.specialPearl ||
        ShopItem.specialRune ||
        ShopItem.specialKnot =>
          ShopGroup.material,
        ShopItem.expeditionCompass ||
        ShopItem.purifyIncense ||
        ShopItem.spareKey ||
        ShopItem.magicLens =>
          ShopGroup.travel,
      };
}

/// 잡화상 (앱 안 시설): 몬스터가 떨어뜨린 마석을 금화로 팔고, 금화로 물건을 산다.
///
/// 위쪽(뒤로 가기 · 미나 · 마석·금화 · 사기/팔기 탭)은 화면 위에 붙어 있고
/// 아래 내용만 굴러간다.
class ShopScreen extends StatefulWidget {
  const ShopScreen({super.key, required this.controller, this.sellGroup});

  final AppController controller;

  /// 주면 「팔기」 탭의 이 묶음이 열린 채로
  final SellGroup? sellGroup;

  static String reason(PurchaseCheck check, ShopItemInfo info, int gold, {int? price}) =>
      switch (check) {
        PurchaseCheck.ok => '',
        // 다시 살 수 있는 때
        PurchaseCheck.limitReached =>
          info.limit == ShopLimit.perDay ? '내일 다시' : '월요일에 다시',
        PurchaseCheck.notEnoughCrystals => '금화 ${(price ?? info.price) - gold} 부족',
        PurchaseCheck.needsLocation => '위치를 켜 주세요',
        PurchaseCheck.levelTooLow => 'Lv.${info.minLevel}부터',
        PurchaseCheck.bagFull => '가방이 가득 찼어요',
      };

  static String boughtLine(ShopItem item) => switch (item) {
        ShopItem.spareKey => '여분의 열쇠를 샀어요. 던전 열쇠가 하나 늘었어요!',
        ShopItem.bulssiPotion => '가방에 넣었어요!',
        ShopItem.magicLens => '마법 돋보기는 더 이상 팔지 않아요.',
        ShopItem.expeditionCompass =>
          '원정 나침반을 가방에 넣었어요. 원정을 보내기 전에 써요!',
        ShopItem.purifyIncense =>
          '성장의 향을 가방에 넣었어요. 몬스터를 잡으러 가는 날 피워요!',
        ShopItem.ironShard ||
        ShopItem.twig ||
        ShopItem.herb ||
        ShopItem.herbSeed ||
        ShopItem.hardWood ||
        ShopItem.tannedLeather ||
        ShopItem.specialPearl ||
        ShopItem.specialRune ||
        ShopItem.specialKnot =>
          '${josa(TownRules.info(item).name, '을/를')} 재료 주머니에 넣었어요.',
        ShopItem.healSmall ||
        ShopItem.heal ||
        ShopItem.manaSmall ||
        ShopItem.mana ||
        ShopItem.jobManaSmall ||
        ShopItem.jobMana =>
          '가방에 넣었어요. 필요할 때 가방에서 마셔요!',
      };

  /// 카드의 짧은 효과 한 줄
  static String effectLine(AppController c, ShopItem item) {
    final i = TownRules.info(item);
    String pct(double r) => '${(r * 100).round()}%';
    if (i.hpRatio > 0) return 'HP ${pct(i.hpRatio)} 회복';
    if (i.mpRatio > 0) return '기력 ${pct(i.mpRatio)} 회복';
    if (i.jobMpRatio > 0) return 'MP ${pct(i.jobMpRatio)} 회복';
    return switch (item) {
      ShopItem.bulssiPotion =>
        c.farewellDone ? '펫 경험치·친밀도' : '던전 스킬 게이지 빨리',
      ShopItem.spareKey => '오늘 던전 열쇠 +1',
      ShopItem.expeditionCompass => '다음 원정 이동 시간 절반',
      ShopItem.purifyIncense => '피운 날 몬스터 경험치 더',
      ShopItem.magicLens => '주변 안개 걷기',
      ShopItem.ironShard => '무기 재료',
      ShopItem.twig => '지팡이 재료',
      ShopItem.herb => '회복 물약 재료',
      ShopItem.herbSeed => '약초밭에 심는 씨앗',
      _ => '',
    };
  }

  /// 가진 수 (가방·재료 주머니). 여분의 열쇠는 던전 열쇠 수
  static int owned(AppController c, ShopItem item) {
    final mat = TownRules.info(item).material;
    if (mat != null) return c.player.materialCount(mat);
    if (item == ShopItem.spareKey) return c.player.gauge.keysAvailable;
    if (TownRules.bagItems.contains(item)) return c.bagCount(item);
    return 0;
  }

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  @override
  void initState() {
    super.initState();
    Bgm.instance.push(this, BgmTrack.town);
  }

  AppController get c => widget.controller;

  late int _tab = widget.sellGroup != null ? 1 : 0;

  /// 사기 탭 묶음 칩 (null = 전체)
  ShopGroup? _group;

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    return Scaffold(
      backgroundColor: AppColors.deepNight,
      body: NightBackground(
        header: true,
        interior: 'shop',
        child: ListenableBuilder(
          listenable: c,
          builder: (context, _) {
            final p = c.player;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ── 위쪽 묶음 (붙어 있음)
                Padding(
                  key: const Key('shopHeader'),
                  padding: EdgeInsets.fromLTRB(14, pad.top + 6, 14, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      OrnateTopBar(
                        title: '잡화상',
                        onBack: () => Navigator.of(context).maybePop(),
                      ),
                      const SizedBox(height: 6),
                      // 정령 띠 대신 마을 사람이 안내
                      NpcHeader(
                          controller: c,
                          npc: Npc.mina,
                          guide: VillageRules.shopGuide),
                      const SizedBox(height: 6),
                      JobSkillBar(
                          controller: c, places: const [SkillPlace.shop]),
                      ShopWalletLine(manaStones: p.manaStones, gold: p.gold),
                      const SizedBox(height: 4),
                      Row(children: [
                        for (final (i, label) in const [(0, '사기'), (1, '팔기')]) ...[
                          Expanded(
                            child: ShopTabButton(
                              key: Key('shopTab_$i'),
                              label: label,
                              selected: _tab == i,
                              onTap: () => setState(() => _tab = i),
                            ),
                          ),
                          if (i == 0) const SizedBox(width: 8),
                        ],
                      ]),
                      const SizedBox(height: 6),
                    ],
                  ),
                ),
                // ── 아래 내용 (굴러감)
                Expanded(
                  child: Stack(children: [
                    Positioned.fill(
                      child: _tab == 0
                          ? ListView(
                              key: const Key('shopList'),
                              padding: EdgeInsets.fromLTRB(
                                  14, 8, 14, 28 + pad.bottom),
                              children: _buyTab(),
                            )
                          : ShopSellTab(controller: c, group: widget.sellGroup),
                    ),
                    const Positioned(
                      left: 0,
                      right: 0,
                      top: 0,
                      height: 14,
                      child: IgnorePointer(
                        child: DecoratedBox(
                          key: Key('shopHeaderShadow'),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Color(0x99000000), Color(0x00000000)],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ]),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  // ───────────────────────── 사기 탭

  /// 살 수 없는 카드(다 산 것·레벨 전)는 흐리게 맨 아래로
  bool _dim(PurchaseCheck check) => shopDim(check);

  List<Widget> _buyTab() {
    final hasLocation = c.lastFix != null;
    final items = c.shopItems;
    final groups = _group == null ? ShopGroup.values : [_group!];
    return [
      SingleChildScrollView(
        key: const Key('shopChips'),
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (final g in <ShopGroup?>[null, ...ShopGroup.values]) ...[
            ShopChip(
              key: Key('shopChip_${g?.name ?? 'all'}'),
              label: g?.label ?? '전체',
              selected: _group == g,
              onTap: () => setState(() => _group = g),
            ),
            const SizedBox(width: 6),
          ],
        ]),
      ),
      const SizedBox(height: 10),
      for (final g in groups) ...() {
        final mine = [
          for (final i in items)
            if (ShopGroupInfo.of(i.item) == g) i
        ];
        if (mine.isEmpty) return const <Widget>[];
        final checks = {
          for (final i in mine)
            i.item: c.canBuy(i.item, hasLocation: hasLocation)
        };
        final sorted = [
          for (final i in mine)
            if (!_dim(checks[i.item]!)) i,
          for (final i in mine)
            if (_dim(checks[i.item]!)) i,
        ];
        return <Widget>[
          if (_group == null)
            Padding(
              key: Key('shopGroup_${g.name}'),
              padding: const EdgeInsets.fromLTRB(4, 4, 0, 6),
              child: Text(g.label,
                  style: AppText.name(size: 15, color: AppColors.goldBright)),
            ),
          for (var k = 0; k < sorted.length; k += 2) ...[
            EqualHeightRow(gap: 10, children: [
              for (final i in sorted.skip(k).take(2))
                ShopItemCard(
                  key: Key('shopItem_${i.item.name}'),
                  controller: c,
                  info: i,
                  check: checks[i.item]!,
                  dim: _dim(checks[i.item]!),
                  onTap: () => _tapItem(i, checks[i.item]!),
                ),
              if (sorted.length - k == 1) const SizedBox.shrink(),
            ]),
            const SizedBox(height: 10),
          ],
          const SizedBox(height: 4),
        ];
      }(),
    ];
  }

  Future<void> _tapItem(ShopItemInfo info, PurchaseCheck check) => shopTapItem(context, c, info, check);

  @override
  void dispose() {
    Bgm.instance.pop(this);
    super.dispose();
  }
}

/// 하루 · 주 개수를 다 샀거나 레벨이 모자라면 흐리게 (잡화상 · 노점)
bool shopDim(PurchaseCheck check) => check == PurchaseCheck.limitReached || check == PurchaseCheck.levelTooLow;

/// 물건 칸을 누름: 못 사면 이유 알림, 살 수 있으면 개수 고르는 창 → 사기 (잡화상 · 노점)
Future<void> shopTapItem(BuildContext context, AppController c, ShopItemInfo info, PurchaseCheck check) async {
  if (check != PurchaseCheck.ok) {
    showTopNotice(context, switch (check) {
      PurchaseCheck.limitReached => info.limit == ShopLimit.perDay ? '내일 다시 살 수 있어요' : '월요일에 다시 살 수 있어요',
      _ => ShopScreen.reason(check, info, c.player.gold, price: c.shopPrice(info.item)),
    });
    return;
  }
  final n = await showBuySheet(context, c, info);
  if (n == null || n <= 0 || !context.mounted) return;
  final (bought, last) = await c.buyMany(info.item, n);
  if (!context.mounted) return;
  showTopNotice(
      context,
      bought > 0
          ? '${ShopScreen.boughtLine(info.item)}${bought > 1 ? ' ×$bought' : ''}'
          : ShopScreen.reason(last, info, c.player.gold, price: c.shopPrice(info.item)));
}

/// 몇 개 살지 고르기 (시안 ②). 최대가 1이면 − + 없이 바로 확인
/// [price] · [max] 를 주면 그 가게 값으로 (3막 지역 마을 가게)
Future<int?> showBuySheet(
    BuildContext context, AppController c, ShopItemInfo info, {int? price, int? listPrice, int? max}) {
  final max0 = max ?? c.shopMaxBuy(info.item);
  final each = price ?? c.shopPrice(info.item);
  final haggled = each < (listPrice ?? c.listPrice(info.item));
  var n = 1;
  return showGameSheet<int>(
    context: context,
      scroll: false,
    builder: (sheet) => SafeArea(
      child: StatefulBuilder(builder: (sheet, set) {
        final gold = c.player.gold;
        final total = n * each;
        final left = c.shopLeft(info.item);
        final period = info.limit == ShopLimit.perDay ? '오늘' : '이번 주';
        Widget round(IconData icon, Key key, VoidCallback? on) => SizedBox(
              width: 48,
              height: 48,
              child: OutlinedButton(
                key: key,
                onPressed: on,
                style: OutlinedButton.styleFrom(
                  padding: EdgeInsets.zero,
                  shape: const CircleBorder(),
                  side: BorderSide(
                      color: AppColors.gold
                          .withValues(alpha: on == null ? 0.25 : 0.8)),
                ),
                child: Icon(icon,
                    color: on == null ? AppColors.textMuted : AppColors.goldBright),
              ),
            );
        return SingleChildScrollView(
          key: const Key('buySheet'),
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                SizedBox(
                    width: 72, height: 72, child: ShopItemIcon(c: c, info: info)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(c.itemName(info.item),
                          style: AppText.title(19, color: AppColors.text)),
                      const SizedBox(height: 2),
                      KText(c.itemDescription(info.item),
                          style: const TextStyle(
                              color: AppColors.text, fontSize: 13, height: 1.35)),
                    ],
                  ),
                ),
              ]),
              const SizedBox(height: 10),
              KText(
                  '${info.item == ShopItem.spareKey ? '열쇠' : '가진 것'} ${ShopScreen.owned(c, info.item)} · '
                  '$period $left개 더 살 수 있어요',
                  key: const Key('buyOwned'),
                  style: const TextStyle(
                      color: AppColors.textMuted, fontSize: 13)),
              if (max0 > 1) ...[
                const SizedBox(height: 12),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  round(Icons.remove_rounded, const Key('buyMinus'),
                      n > 1 ? () => set(() => n--) : null),
                  SizedBox(
                    width: 72,
                    child: Text('$n',
                        key: const Key('buyCount'),
                        textAlign: TextAlign.center,
                        style: AppText.title(26, color: AppColors.text)),
                  ),
                  round(Icons.add_rounded, const Key('buyPlus'),
                      n < max0 ? () => set(() => n++) : null),
                  const SizedBox(width: 10),
                  TextButton(
                    key: const Key('buyMax'),
                    onPressed: n < max0 ? () => set(() => n = max0) : null,
                    child: Text('최대 $max0',
                        style: const TextStyle(
                            color: AppColors.goldBright,
                            fontWeight: FontWeight.w800)),
                  ),
                ]),
              ],
              const SizedBox(height: 10),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const GameIcon('gold',
                    size: 20, fallback: Icons.monetization_on_rounded),
                const SizedBox(width: 4),
                Text('합계 금화 ${comma(total)}',
                    key: const Key('buyTotal'),
                    style: AppText.name(size: 16, color: AppColors.goldBright)),
                if (haggled) ...[
                  const SizedBox(width: 6),
                  const HaggleTag(),
                ],
                const SizedBox(width: 6),
                Text('(남는 금화 ${comma(gold - total)})',
                    style: const TextStyle(
                        color: AppColors.textMuted, fontSize: 12.5)),
              ]),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(
                  child: OutlinedButton(
                    key: const Key('buyCancel'),
                    onPressed: () => Navigator.of(sheet).pop(),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(46),
                      side: BorderSide(
                          color: AppColors.gold.withValues(alpha: 0.7)),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text('그만두기',
                        style: TextStyle(color: AppColors.text)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: GoldButton(
                    key: const Key('buyConfirm'),
                    label: '$n개 사기',
                    height: 46,
                    fontSize: 16,
                    onPressed: max0 > 0 ? () => Navigator.of(sheet).pop(n) : null,
                  ),
                ),
              ]),
            ],
          ),
        );
      }),
    ),
  );
}

/// 물건 그림
class ShopItemIcon extends StatelessWidget {
  const ShopItemIcon({super.key, required this.c, required this.info});

  final AppController c;
  final ShopItemInfo info;

  @override
  Widget build(BuildContext context) {
    if (info.material case final mat?) return MaterialIcon(mat, size: 48);
    return Image.asset(
        info.item == ShopItem.bulssiPotion
            ? bagIconAsset(c, info.item)
            : 'assets/images/${info.icon}.webp',
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => const GameIcon('gold', size: 48));
  }
}

/// 잡화상 · 피피의 노점 같이 쓰는 물건 칸
class ShopItemCard extends StatelessWidget {
  const ShopItemCard({
    super.key,
    required this.controller,
    required this.info,
    required this.check,
    required this.dim,
    required this.onTap,
  });

  final AppController controller;
  final ShopItemInfo info;
  final PurchaseCheck check;
  final bool dim;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final ok = check == PurchaseCheck.ok;
    final period = info.limit == ShopLimit.perDay ? '오늘' : '이번 주';
    final left = c.shopLeft(info.item);
    final note = switch (check) {
      PurchaseCheck.ok => null,
      _ => ShopScreen.reason(check, info, c.player.gold, price: c.shopPrice(info.item)),
    };
    // #596 칸 모양: 이름 두 줄 · 효과 두 줄 자리를 늘 잡아 두고, 남은 수 줄 · 흥정 표시 자리 · 값 단추가
    // 칸끼리 같은 높이에 오게 (가진 수 줄은 사는 화면에서 뺌)
    const nameStyle = TextStyle(fontSize: 14.5, height: 1.3);
    const effectStyle = TextStyle(color: AppColors.goldBright, fontSize: 11.5, height: 1.3, fontWeight: FontWeight.w700);
    const small = TextStyle(fontSize: 11.5, height: 1.3);
    // 글자 크기 설정에 맞춰 줄 자리를 늘려요 (같은 줄의 칸끼리는 같은 높이).
    final ts = MediaQuery.textScalerOf(context);
    double lines(double size, int n) => ts.scale(size) * 1.3 * n + 2;
    final haggled = c.shopPrice(info.item) < c.listPrice(info.item);
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 44, height: 44, child: ShopItemIcon(c: c, info: info)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: lines(14.5, 2),
                  child: KText(c.itemName(info.item),
                      key: Key('shopName_${info.item.name}'),
                      maxLines: 2,
                      style: AppText.name(size: 14.5, color: AppColors.text).merge(nameStyle)),
                ),
                SizedBox(
                  height: lines(11.5, 2),
                  child: KText(ShopScreen.effectLine(c, info.item), maxLines: 2, style: effectStyle),
                ),
              ],
            ),
          ),
        ]),
        const SizedBox(height: 4),
        // 남은 수 · 못 사는 까닭 (두 줄 자리)
        SizedBox(
          height: lines(11.5, 2),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (!dim)
              Text('$period $left개 남음',
                  key: Key('left_${info.item.name}'),
                  maxLines: 1,
                  style: small.copyWith(color: AppColors.text))
            else
              KText(note ?? '',
                  key: Key('again_${info.item.name}'),
                  maxLines: 2,
                  style: small.copyWith(color: AppColors.textMuted, fontWeight: FontWeight.w700)),
            if (!dim && note != null)
              KText(note,
                  key: Key('short_${info.item.name}'),
                  maxLines: 1,
                  style: small.copyWith(color: const Color(0xFFE5A0A0), fontWeight: FontWeight.w700)),
          ]),
        ),
        const SizedBox(height: 4),
        // 흥정으로 깎인 값 — 단추 바로 위 정해진 자리 (없는 칸도 같은 자리를 비워 둠)
        SizedBox(
          height: lines(12, 1).clamp(18, 99).toDouble(),
          child: haggled
              ? Row(
                  key: Key('haggle_${info.item.name}'),
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(comma(c.listPrice(info.item)),
                        key: Key('was_${info.item.name}'),
                        style: const TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 12,
                            decoration: TextDecoration.lineThrough,
                            decorationColor: AppColors.textMuted)),
                    const SizedBox(width: 6),
                    const HaggleTag(),
                  ],
                )
              : null,
        ),
        const SizedBox(height: 3),
        GoldButton(
          key: Key('price_${info.item.name}'),
          label: comma(c.shopPrice(info.item)),
          leading: const GameIcon('gold',
              size: 18, fallback: Icons.monetization_on_rounded),
          height: 38,
          fontSize: 15,
          onPressed: ok ? onTap : null,
        ),
      ],
    );
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: OrnatePanel(
        padding: const EdgeInsets.all(10),
        child: dim ? Opacity(opacity: 0.5, child: body) : body,
      ),
    );
  }
}


/// 공용 「흥정」으로 깎인 값 옆 작은 표시
class HaggleTag extends StatelessWidget {
  const HaggleTag({super.key});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
        decoration: BoxDecoration(
          color: const Color(0x3348B36B),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: const Color(0xFF6FCF8E), width: 0.8),
        ),
        child: const Text('흥정',
            style: TextStyle(
                color: Color(0xFF8BE0A4), fontSize: 10.5, fontWeight: FontWeight.w800)),
      );
}

/// 탭 바로 위 오른쪽 작은 한 줄 (마석 · 금화)
class ShopWalletLine extends StatelessWidget {
  const ShopWalletLine({super.key, required this.manaStones, required this.gold});

  final int manaStones;
  final int gold;

  @override
  Widget build(BuildContext context) {
    Widget one(String icon, IconData fb, int n, Key key) => Row(
          key: key,
          mainAxisSize: MainAxisSize.min,
          children: [
            GameIcon(icon, size: 18, fallback: fb),
            const SizedBox(width: 3),
            Text(comma(n),
                style: const TextStyle(
                    color: AppColors.text,
                    fontSize: 13,
                    fontWeight: FontWeight.w800)),
          ],
        );
    return Row(
      key: const Key('shopWallet'),
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        one('mana_stone', Icons.diamond_rounded, manaStones,
            const Key('shopWallet_mana')),
        const SizedBox(width: 12),
        one('gold', Icons.monetization_on_rounded, gold,
            const Key('shopWallet_gold')),
      ],
    );
  }
}

class ShopTabButton extends StatelessWidget {
  const ShopTabButton(
      {super.key,
      required this.label,
      required this.selected,
      required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            gradient: selected ? kGoldGradient : null,
            color: selected ? null : const Color(0xAA12153A),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.gold.withValues(alpha: 0.7)),
          ),
          child: Text(label,
              maxLines: 1,
              style: TextStyle(
                  color: selected ? AppColors.goldInk : AppColors.text,
                  fontWeight: FontWeight.w800,
                  fontSize: 15)),
        ),
      );
}

class ShopChip extends StatelessWidget {
  const ShopChip(
      {super.key,
      required this.label,
      required this.selected,
      required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          height: 32,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: selected ? const Color(0x55F2C14E) : const Color(0x8812153A),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
                color: selected
                    ? AppColors.goldBright
                    : AppColors.gold.withValues(alpha: 0.45)),
          ),
          child: Text(label,
              style: TextStyle(
                  color: selected ? AppColors.goldBright : AppColors.text,
                  fontSize: 13,
                  fontWeight: FontWeight.w700)),
        ),
      );
}
