import 'package:flutter/widgets.dart';

import '../../data/storage/record_store.dart';
import '../../core/rules/pet_rules.dart';
import '../../core/rules/season_rules.dart';
import '../pets/pet_art.dart';
import 'spirit_art.dart';


/// 불씨의 빛 색 (묶음 14 A4: 날씨 대신 계절): 여름 황금, 봄 분홍, 가을 주황, 겨울 흰색, 밤 보라
enum BulssiMood { gold, spring, night, snow, autumn }

extension BulssiMoodColor on BulssiMood {
  Color get color => switch (this) {
        BulssiMood.gold => const Color(0xFFF5C451),
        BulssiMood.spring => const Color(0xFFF7A8C8),
        BulssiMood.autumn => const Color(0xFFF0A050),
        BulssiMood.night => const Color(0xFFB08CF0),
        BulssiMood.snow => const Color(0xFFF4F7FF),
      };
}

class BulssiMoods {
  BulssiMoods._();

  /// 밤(저녁 8시 ~ 아침 6시)은 보라, 그 밖에는 황금. 기기 시간만 쓴다
  /// (날씨 기능은 묶음 13에서 뺐다).
  static BulssiMood of({required DateTime now}) {
    final night = now.hour >= 20 || now.hour < 6;
    if (night) return BulssiMood.night;
    return switch (SeasonRules.of(now)) {
      Season.spring => BulssiMood.spring,
      Season.summer => BulssiMood.gold,
      Season.autumn => BulssiMood.autumn,
      Season.winter => BulssiMood.snow,
    };
  }
}

/// 화면 어디서나 불씨 색과 이름을 알 수 있게 내려 준다
class BulssiScope extends InheritedWidget {
  const BulssiScope({
    super.key,
    required this.mood,
    required this.spiritName,
    this.kind = SpiritKind.fire,
    this.petSpecies,
    this.petAdult = false,
    this.petEvo,
    required super.child,
  });

  /// 묶음 92 #459: 진화한 동행 펫
  final PetEvo? petEvo;

  /// 정령이 떠난 뒤 데리고 다니는 펫 (11-11 #38). 있으면 그림·빛이 펫으로 바뀐다.
  final PetSpecies? petSpecies;
  final bool petAdult;

  final BulssiMood mood;
  final String spiritName;

  /// 함께하는 정령 종류
  final SpiritKind kind;

  /// 정령 빛 색: 속성 색을 바탕으로, 비·눈·밤에는 살짝 물든다
  Color get glow {
    final base = petSpecies != null ? petColor(petSpecies!) : spiritColor(kind);
    if (mood == BulssiMood.gold) return base;
    return Color.lerp(base, mood.color, 0.35)!;
  }

  static BulssiScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<BulssiScope>();

  @override
  bool updateShouldNotify(BulssiScope oldWidget) =>
      mood != oldWidget.mood ||
      spiritName != oldWidget.spiritName ||
      kind != oldWidget.kind ||
      petSpecies != oldWidget.petSpecies ||
      petAdult != oldWidget.petAdult ||
      petEvo != oldWidget.petEvo;
}

/// 지금 함께하는 동료 그림: 정령, 또는 정령이 떠난 뒤의 펫
class CompanionArt extends StatelessWidget {
  const CompanionArt(
      {super.key, this.size = 64, this.mood = SpiritMood.normal, this.kind});

  final double size;
  final SpiritMood mood;

  /// 정령 종류를 따로 정할 때 (없으면 [BulssiScope])
  final SpiritKind? kind;

  @override
  Widget build(BuildContext context) {
    final scope = BulssiScope.maybeOf(context);
    final pet = scope?.petSpecies;
    if (pet != null && kind == null) {
      return SizedBox(
          width: size,
          height: size * 1.1,
          child: Center(
              child: PetArt(species: pet, adult: scope!.petAdult, evo: scope.petEvo, size: size)));
    }
    return SpiritArt(
        kind: kind ?? scope?.kind ?? SpiritKind.fire,
        size: size,
        name: scope?.spiritName,
        mood: mood);
  }
}

/// 묶음 72 더하기: 전투 무대의 동행 (펫이면 전투용 펫 그림, 아니면 정령 전투 그림)
class BattleCompanion extends StatelessWidget {
  const BattleCompanion({super.key, this.size = 54});

  final double size;

  @override
  Widget build(BuildContext context) {
    final scope = BulssiScope.maybeOf(context);
    final pet = scope?.petSpecies;
    if (pet != null) {
      return PetBattleArt(species: pet, adult: scope!.petAdult, evo: scope.petEvo, size: size);
    }
    final kind = scope?.kind ?? SpiritKind.fire;
    return Image.asset('assets/images/spirit_${kind.name}_battle.webp',
        key: Key('spiritBattle_${kind.name}'),
        width: size,
        height: size,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) =>
            SpiritArt(kind: kind, size: size, name: scope?.spiritName));
  }
}

/// 원정에 쓰는 힘의 이름 (#183: 모든 레벨에서 「기력」)
String mpLabel(BuildContext context) => '기력';

/// 던전 스킬 이름: 정령의 일격, 또는 동행 펫의 스킬
String skillLabel(BuildContext context) {
  final scope = BulssiScope.maybeOf(context);
  final pet = scope?.petSpecies;
  return pet == null ? '정령의 일격!' : '${scope!.petEvo?.skillName ?? PetRules.info(pet).skillName}!';
}
