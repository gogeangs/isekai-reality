import 'dart:math' as math;

import '../models/armory.dart';
import 'act3_rules.dart';
import 'bag_rules.dart';
import 'element_rules.dart';
import 'equipment_rules.dart';
import 'extra_rules.dart';
import 'materials.dart';
import 'process_rules.dart';
import 'region_rules.dart';

/// #555 3막 상점 하루 진열 (피피 노점 · 지역 2~5 마을 가게)
/// 지역 일반 장비 6부위 중 무작위 · 대장간 가공 재료(가공 한 번 몫 묶음) · 칸마다 하루 한 번
enum StockKind { equip, mat }

class StockSlot {
  const StockSlot.equip({required this.slot, required this.item, required this.price})
      : kind = StockKind.equip,
        recipe = null;
  const StockSlot.mat({required this.slot, required ProcessRecipe this.recipe, required this.price})
      : kind = StockKind.mat,
        item = null;

  final int slot;
  final StockKind kind;

  /// 장비 칸: 진열된 장비 (uid는 살 때 새로 붙임)
  final EquipItem? item;

  /// 재료 칸: 이 가공 한 번에 드는 재료 묶음
  final ProcessRecipe? recipe;

  /// 원래 값 (흑등 상회 웃돈 · 흥정 전)
  final int price;

  Map<MaterialId, int> get mats => recipe?.inputs ?? const {};
}

abstract final class StockRules {
  /// 장비 칸 · 재료 칸 (진열대 · 등불이면 장비 칸 하나 더)
  static const int equipSlots = 2;
  static const int matSlots = 2;
  static const int moreEquipSlots = 1;

  /// 재료 칸 번호는 10부터 (장비 칸이 늘어도 다 팔림 기록이 섞이지 않게)
  static const int matSlotBase = 10;

  /// #570 「여정 특가」 — 진열 값 = 잡화상에 파는 값 × 0.8 (장비 · 재료 묶음 모두). 사서 바로 팔면 약 +25%.
  /// 칸마다 하루 한 번 · 지역마다 따로라 하루 이득은 정해진 만큼
  static const double equipMult = 0.8;
  static const double matMult = 0.8;

  /// 지역마다 대장간 가공 후보 (미스릴 광석 빼고)
  static List<String> matPool(int regionNo) => switch (regionNo) {
        0 => const ['ingot', 'silverIngot', 'wood', 'leatherRat'],
        1 => const ['silverIngot', 'wood', 'leatherBoar', 'runeStone'],
        2 => const ['silverIngot', 'darkIronIngot', 'leatherBoar', 'runeStone'],
        3 => const ['darkIronIngot', 'wood', 'leatherBoar', 'runeStone'],
        _ => const ['darkIronIngot', 'silverIngot', 'leatherBoar', 'runeStone'],
      };

  static ProcessRecipe recipe(String id) => ProcessRules.all.firstWhere((r) => r.id == id);

  /// 지역 번호 (발드린 0 · 셀레니아 1 · …)의 일반 장비
  static List<EquipBase> gearOf(int regionNo) =>
      regionNo == 0 ? Act3Rules.baldrinGear : RegionRules.all[regionNo - 1].gear;

  static Element? elementOf(int regionNo, EquipBase b) {
    if (regionNo == 0) return b == EquipBase.baldrinWeapon ? Element.light : null;
    final r = RegionRules.all[regionNo - 1];
    return b == r.gear.first ? r.weaponElement : null;
  }

  /// 10 단위로 내림 (작은 값은 1 단위) — 되팔 값보다 늘 낮게
  static int _down(num v) => v >= 100 ? (v / 10).floor() * 10 : math.max(1, v.floor());

  static int equipPrice(EquipItem e) => _down(BagRules.equipPrice(e) * equipMult);

  /// 재료 묶음을 잡화상에 그대로 판 값
  static int matSell(ProcessRecipe r) =>
      r.inputs.entries.fold<int>(0, (s, e) => s + BagRules.materialPrice(e.key) * e.value);

  static int matPrice(ProcessRecipe r) => _down(matSell(r) * matMult);

  /// 날 · 지역 · 사람마다 정해지는 씨앗 (같은 날 다시 열어도 같은 진열)
  static int seed(String day, int regionNo, String salt) {
    var h = 0x811c9dc5;
    for (final c in 'stock|$day|$regionNo|$salt'.codeUnits) {
      h ^= c;
      h = (h * 0x01000193) & 0x7fffffff;
    }
    return h;
  }

  /// 그날의 진열 (장비 칸 먼저, 그다음 재료 칸)
  static List<StockSlot> build({required int regionNo, required String day, String salt = '', bool more = false}) {
    final rng = math.Random(seed(day, regionNo, salt));
    final gear = [...gearOf(regionNo)]..shuffle(rng);
    final nEquip = equipSlots + (more ? moreEquipSlots : 0);
    final out = <StockSlot>[];
    for (var i = 0; i < nEquip; i++) {
      final base = gear[i % gear.length];
      final grade = EquipmentRules.rollGrade(rng, rare: false);
      final item = EquipItem(
        uid: 'stock',
        base: base,
        grade: grade,
        extras: ExtraRules.roll(grade, rng, act: 3),
        extraAct: 3,
        element: elementOf(regionNo, base),
      );
      out.add(StockSlot.equip(slot: i, item: item, price: equipPrice(item)));
    }
    // 재료 칸은 따로 굴림 (장비 칸 수가 바뀌어도 같은 재료)
    final pool = [...matPool(regionNo)]..shuffle(math.Random(seed(day, regionNo, '$salt|mat')));
    for (var i = 0; i < matSlots; i++) {
      final r = recipe(pool[i]);
      out.add(StockSlot.mat(slot: matSlotBase + i, recipe: r, price: matPrice(r)));
    }
    return out;
  }
}
