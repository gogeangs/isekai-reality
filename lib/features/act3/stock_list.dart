import 'package:flutter/material.dart' hide Element;

import '../../app_controller.dart';
import '../../core/format.dart';
import '../../core/rules/rules.dart';
import '../../theme/app_colors.dart';
import '../../theme/game_sheet.dart';
import '../../theme/ornaments.dart';
import '../../theme/top_notice.dart';
import '../smithy/equipment_view.dart';
import '../town/bag_tab.dart' show EquipCompareBox;
import '../town/material_view.dart';
import '../town/shop_screen.dart' show HaggleTag;

/// #555 3막 상점 하루 진열 (피피 노점 · 지역 마을 가게). [region] 이 null 이면 발드린
class StockList extends StatelessWidget {
  const StockList({super.key, required this.controller, this.region});

  final AppController controller;
  final RegionContent? region;

  static String matLabel(StockSlot s) =>
      s.mats.entries.map((e) => '${Materials.info(e.key).name} ${e.value}').join(' · ');

  /// #570 가게 제목 옆 「여정 특가」 (흑등 상회 웃돈일 때는 없음)
  static Widget dealTag() => Container(
        key: const Key('stockDealTag'),
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          color: const Color(0x33F2C14E),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.gold.withValues(alpha: 0.7)),
        ),
        child: const Text('여정 특가',
            style: TextStyle(color: AppColors.goldBright, fontSize: 11, fontWeight: FontWeight.w800)),
      );

  static String reason(PurchaseCheck c) => switch (c) {
        PurchaseCheck.notEnoughCrystals => '금화가 모자라요',
        PurchaseCheck.bagFull => '가방이 가득 찼어요',
        PurchaseCheck.limitReached => '다 팔렸어요 · 내일 또 와요',
        _ => '지금은 살 수 없어요',
      };

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final slots = c.stockOf(region);
    return Column(
      key: const Key('stockList'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final s in slots) _row(context, s),
      ],
    );
  }

  Widget _row(BuildContext context, StockSlot s) {
    final c = controller;
    final sold = c.stockSold(region, s);
    final price = c.stockPrice(region, s);
    final check = c.stockCanBuy(region, s);
    final item = s.item;
    final icon = item != null
        ? EquipIcon(base: item.base, grade: item.grade, size: 44)
        : MaterialIcon(s.recipe!.inputs.keys.first, size: 44);
    final title = item != null
        ? EquipName(item, size: 14)
        : Text(matLabel(s),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: AppColors.text, fontSize: 14, fontWeight: FontWeight.w700));
    final sub = item != null
        ? '${EquipmentRules.gradeLabel(item.grade)} · ${EquipmentRules.slotLabel(item.slot)}'
        : '가공 한 번 몫 → ${Materials.info(s.recipe!.output).name}${s.recipe!.count > 1 ? ' ${s.recipe!.count}개' : ''}';
    final info = Row(children: [
      SizedBox(width: 44, height: 44, child: icon),
      const SizedBox(width: 8),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          title,
          KText(sub,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: AppColors.textMuted, fontSize: 11.5)),
        ]),
      ),
    ]);
    final row = Row(children: [
      // #571 장비 칸(그림 · 이름)을 누르면 가방 장비 상세와 같은 창
      Expanded(
        child: item == null
            ? info
            : InkWell(
                key: Key('stockInfo_${s.slot}'),
                borderRadius: BorderRadius.circular(10),
                onTap: () => _detail(context, s),
                child: info,
              ),
      ),
      if (sold)
        const KText('다 팔렸어요 · 내일 또',
            style: TextStyle(color: AppColors.textMuted, fontSize: 12, fontWeight: FontWeight.w700))
      else ...[
        if (price < s.price && !(region != null && c.regionShopDark(region!))) ...[
          const HaggleTag(),
          const SizedBox(width: 4),
        ],
        TextButton(
          key: Key('stockBuy_${s.slot}'),
          style: gameButtonStyle(gold: check == PurchaseCheck.ok),
          onPressed: () => _buy(context, s),
          child: Text('금화 $price'),
        ),
      ],
    ]);
    return Padding(
      key: Key('stock_${s.slot}'),
      padding: const EdgeInsets.only(top: 8),
      child: Opacity(opacity: sold ? 0.5 : 1, child: row),
    );
  }

  /// #571 진열 장비 상세 — 등급 · 부위 · 기본 · 추가 능력 · 특성 · 지금 낀 것과 비교 · 「금화 ○○로 사기」
  Future<void> _detail(BuildContext context, StockSlot s) async {
    final c = controller;
    final item = s.item;
    if (item == null) return;
    await showGameSheet<void>(
      context: context,
      builder: (sheet) => SafeArea(
        child: ListenableBuilder(
          listenable: c,
          builder: (sheet, _) {
            final sold = c.stockSold(region, s);
            final price = c.stockPrice(region, s);
            final check = c.stockCanBuy(region, s);
            final worn = c.armory.wornIn(item.slot);
            return Padding(
              key: const Key('stockDetail'),
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(children: [
                    SizedBox(width: 64, height: 64, child: EquipIcon(base: item.base, grade: item.grade, size: 64)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        EquipName(item),
                        Text('${EquipmentRules.gradeLabel(item.grade)} · ${EquipmentRules.slotLabel(item.slot)}',
                            style: const TextStyle(color: AppColors.textMuted, fontSize: 13)),
                      ]),
                    ),
                  ]),
                  const SizedBox(height: 12),
                  ItemStats(item, compare: worn, fontSize: 14),
                  const SizedBox(height: 6),
                  EquipCompareBox(item: item, worn: worn),
                  const SizedBox(height: 14),
                  GoldButton(
                    key: const Key('stockDetailBuy'),
                    label: sold ? '다 팔렸어요 · 내일 또' : '금화 $price로 사기',
                    onPressed: sold
                        ? null
                        : () async {
                            if (check != PurchaseCheck.ok) {
                              showTopNotice(context, reason(check));
                              return;
                            }
                            final res = await c.stockBuy(region, s);
                            if (!sheet.mounted) return;
                            Navigator.of(sheet).pop();
                            if (!context.mounted) return;
                            showTopNotice(
                                context,
                                res == PurchaseCheck.ok
                                    ? '${josa(item.name, '을/를')} 샀어요 · 가방에 넣었어요'
                                    : reason(res));
                          },
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _buy(BuildContext context, StockSlot s) async {
    final c = controller;
    final check = c.stockCanBuy(region, s);
    if (check != PurchaseCheck.ok) {
      showTopNotice(context, reason(check));
      return;
    }
    final price = c.stockPrice(region, s);
    final item = s.item;
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => GameAlert(
        title: KText(item != null ? item.name : '가공 재료 묶음',
            textAlign: TextAlign.center,
            style: AppText.title(19, color: item != null ? equipGradeColor(item.grade) : AppColors.text)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          if (item != null) ...[
            EquipIcon(base: item.base, grade: item.grade, size: 72),
            const SizedBox(height: 8),
            ItemStats(item, fontSize: 13),
            const SizedBox(height: 6),
            EquipCompareBox(item: item, worn: c.armory.wornIn(item.slot)),
          ] else ...[
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (final m in s.mats.keys) ...[
                MaterialIcon(m, size: 48),
                const SizedBox(width: 6),
              ],
            ]),
            const SizedBox(height: 8),
            KText(matLabel(s),
                textAlign: TextAlign.center, style: const TextStyle(color: AppColors.text, fontSize: 14)),
          ],
          const SizedBox(height: 8),
          KText('금화 $price에 살까요? 이 칸은 오늘 한 번만 살 수 있어요.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('그만둘래요')),
          TextButton(
              key: const Key('stockBuyYes'), onPressed: () => Navigator.pop(d, true), child: const Text('살게요')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final res = await c.stockBuy(region, s);
    if (!context.mounted) return;
    showTopNotice(
        context,
        res == PurchaseCheck.ok
            ? item != null
                ? '${josa(item.name, '을/를')} 샀어요 · 가방에 넣었어요'
                : '가공 재료를 샀어요'
            : reason(res));
  }
}
