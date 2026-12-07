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

  /// 장비 값 = 잡화상에 파는 값 × 4 (10 단위 올림) — 사서 되팔면 늘 손해
  static const int equipMult = 4;

  /// 재료 묶음 값 = max(재료를 판 값, 가공해서 나온 것을 판 값 + 가공 금화) × 3 (10 단위 올림)
  static const int matMult = 3;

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

  static int _up10(num v) => ((v / 10).ceil() * 10).toInt();

  static int equipPrice(EquipItem e) => _up10(BagRules.equipPrice(e) * equipMult);

  static int matPrice(ProcessRecipe r) {
    final ins = r.inputs.entries.fold<int>(0, (s, e) => s + BagRules.materialPrice(e.key) * e.value);
    final outs = BagRules.materialPrice(r.output) * r.count + r.gold;
    return _up10(math.max(ins, outs) * matMult);
  }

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
