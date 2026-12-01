part of '../app_controller.dart';

/// 묶음 92 #459: 진화 갈래 하나의 비용 (가진 수 / 필요 수)
class EvoCost {
  const EvoCost({required this.stones, required this.gems, this.gem});

  /// 가진 진화의 돌
  final int stones;

  /// 쓸 수 있는 속성 보석 (현자 갈래는 모든 속성 보석 합)
  final int gems;

  /// 그 갈래 속성 보석 (현자 갈래는 null → 아무 보석)
  final MaterialId? gem;

  bool get stoneOk => stones >= PetRules.evoStones;
  bool get gemOk => gems >= PetRules.evoGems;
  bool get ok => stoneOk && gemOk;
}

/// 묶음 92 #459: 펫 진화 (일반 · 희귀 12종, Lv.20에 두 갈래 중 하나, 한 번 고르면 끝)
extension PetEvoOps on AppController {
  static const List<MaterialId> _allGems = [
    MaterialId.gemFire,
    MaterialId.gemWater,
    MaterialId.gemWind,
    MaterialId.gemEarth,
    MaterialId.gemLight,
    MaterialId.gemDark,
    MaterialId.gemIce,
    MaterialId.gemThunder,
    MaterialId.gemMetal,
    MaterialId.gemPoison,
  ];

  EvoCost evoCost(PetEvo e) {
    final stones = player.materialExact(MaterialId.evoStone);
    final el = e.element;
    if (el == null) {
      return EvoCost(stones: stones, gems: _allGems.fold(0, (t, g) => t + player.materialExact(g)));
    }
    final gem = Materials.elementGem(el);
    return EvoCost(stones: stones, gems: player.materialExact(gem), gem: gem);
  }

  /// 지금 진화할 수 있는지 (Lv.20 + 어느 한 갈래 재료)
  bool canEvolveNow(Pet p) => p.canEvolve && PetRules.evosOf(p.species).any((e) => evoCost(e).ok);

  /// 진화할 수 있는 펫이 있는지
  bool get hasEvolvable => _pets.pets.any(canEvolveNow);

  /// 빨간 점: 진화할 수 있는 펫이 있고 오늘 펫 화면을 아직 안 열었으면
  bool get evoDot => farewellDone && hasEvolvable && _pets.evoSeenDay != DailyRecord.dayKeyOf(_clock());

  /// 펫 화면을 열면 그날은 점이 사라진다
  Future<void> seeEvoDot() async {
    final day = DailyRecord.dayKeyOf(_clock());
    if (!evoDot) return;
    await _savePets(_pets.copyWith(evoSeenDay: day));
  }

  /// [uid] 펫을 [code] 갈래로 진화시킨다. 재료가 모자라거나 이미 진화했으면 false
  Future<bool> evolvePet(String uid, String code) => _serial(() async {
        final p = _pets.byUid(uid);
        if (p == null || !p.canEvolve) return false;
        final e = PetRules.evoOf(p.species, code);
        if (e == null) return false;
        final cost = evoCost(e);
        if (!cost.ok) return false;
        final spend = <String, int>{MaterialId.evoStone.name: PetRules.evoStones};
        if (cost.gem case final g?) {
          spend[g.name] = PetRules.evoGems;
        } else {
          // 현자 갈래: 많이 가진 보석부터 섞어서
          final have = [for (final g in _allGems) (g, player.materialExact(g))]
            ..sort((a, b) => b.$2.compareTo(a.$2));
          var left = PetRules.evoGems;
          for (final (g, n) in have) {
            if (left <= 0) break;
            final take = math.min(n, left);
            if (take > 0) spend[g.name] = take;
            left -= take;
          }
        }
        final today = await _todayRecord();
        await _save(today.copyWith(spends: DailyRecord.addCounts(today.spends, spend)));
        await _savePets(_pets.copyWith(pets: [
          for (final x in _pets.pets) x.uid == uid ? x.copyWith(evoElement: code) : x,
        ]));
        _notify();
        return true;
      });

  /// 묶음 92 #459: 진화의 돌을 얻는다 (가방 넣기 규칙 그대로 — 가득하면 우편함). 얻었으면 true
  Future<bool> _giveEvoStone(String title) async {
    await _admitBag({MaterialId.evoStone.name: 1}, title: title);
    _evoStoneGot = true;
    return true;
  }

  /// 방금 진화의 돌을 얻었는지 (결과 화면이 한 번 보여 주고 비움)
  bool takeEvoStoneGot() {
    final g = _evoStoneGot;
    _evoStoneGot = false;
    return g;
  }
}
