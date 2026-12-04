import 'dart:math' as math;

import 'alchemy_rules.dart';
import 'bag_rules.dart';
import 'town_rules.dart';

/// 묶음 97 #494: 물약 값 — 사는 것보다 만들기, 재료로 파는 것보다 물약으로 팔기 (숨은 값)
class PotionPriceRules {
  PotionPriceRules._();

  /// 막마다 잡화상 · 노점 · 지역 상점 물약 값 배수 (1막 ×1 · 2막 ×1.5 · 3막 ×2 · 4막~ ×3)
  static double actMult(int act) => switch (act) {
        <= 1 => 1,
        2 => 1.5,
        3 => 2,
        _ => 3,
      };

  /// 회복 · 기력 · 마나 물약인지 (막마다 값이 오르는 물건)
  static bool isPotion(ShopItem i) {
    final info = TownRules.info(i);
    return info.hpRatio > 0 || info.mpRatio > 0 || info.jobMpRatio > 0;
  }

  /// 그 막의 사는 값 (물약만 오름). 파는 값보다 늘 [buyOverSell]배 이상 (되팔아 이득 없게)
  static int buyPrice(ShopItem i, int act) {
    final p = TownRules.info(i).price;
    if (!isPotion(i) || p <= 0) return p;
    return math.max((p * actMult(act)).round(), (itemSell(i) * buyOverSell).ceil());
  }

  static const double buyOverSell = 1.25;

  /// 공방 물약 한 개를 만드는 재료 값 (재료 파는 값 합 ÷ 나오는 개수)
  static double craftValue(PotionInfo p) {
    var sum = 0;
    for (final m in p.recipe) {
      sum += BagRules.materialPrice(m);
    }
    return sum / (p.yields <= 0 ? 1 : p.yields);
  }

  /// 만든 물약이 재료로 파는 것보다 이만큼 더 (보통 · 좋음 · 최상)
  static const double sellOverCraft = 1.3;
  static const List<double> qualityMult = [1, 1.3, 1.6];

  /// 공방 물약 파는 값 (품질 [quality] 0 보통 · 1 좋음 · 2 최상)
  static int sellOf(PotionInfo p, {int quality = 0}) =>
      (craftValue(p) * sellOverCraft * qualityMult[quality.clamp(0, 2)]).ceil();

  /// 공방 물약 키('healBig', 'healBig*' …)로 파는 값 (수상한 물약은 0)
  static int sellKey(String key) {
    final k = AlchemyRules.parseKey(key);
    if (k == null) return 0;
    return sellOf(AlchemyRules.info(k.id), quality: k.quality.index);
  }

  /// 잡화상 물건을 팔 때: 물약이면 공방 물약 값 (넣은 재료 값보다 조금 더), 아니면 예전처럼 절반
  static int itemSell(ShopItem i) {
    final base = TownRules.info(i).price;
    if (!isPotion(i)) return base ~/ 2;
    final made = AlchemyRules.all.where((p) => p.shopItem == i).firstOrNull;
    return made == null ? base ~/ 2 : sellOf(made);
  }
}
