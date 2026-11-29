import 'dart:math' as math;

import 'act3_rules.dart';
import 'ash_turn_rules.dart' show AshTurnSkill;
import 'battle_rules.dart';
import 'monsters.dart';

/// 묶음 87 #439: 3막 등불 보스 다섯을 턴제로.
///
/// 하이랜드 수호자 턴제(묶음 83)와 같은 틀: 보스 옆 말풍선이 「다음 턴에 할 일」을 미리 알려 주고
/// (큰 기술은 붉은 테 + 이름 + 한 줄), 처음 싸울 땐 맞는 명령에 초록 테.
/// 한 턴 = 내 명령 → 펫(자동) → 동료 둘(자동 공격) → 보스.
/// 동료 스킬은 몇 턴마다 차고, 차면 금색 「○○ 스킬」 버튼이 켜져 그 턴 내 명령 대신 쓸 수 있다.
/// 보스마다 특별 규칙 하나 (굳은 갑옷 · 바퀴 조각 · 뿌리 묶기 · 반격 자세 · 오르벤 3단계).
///
/// 숫자는 모두 숨김 · 개발 제안값. 기준: 그 지역 레벨의 「새 기준 각성자 + 이야기 동료 둘」이
/// 예고를 보고 싸우면 대략 12~16턴.
enum LampBoss { armor, cart, elder, captain, orben }

enum LampCmd { strike, skill1, skill2, guard, potion, ally0, ally1 }

/// 보스가 다음 턴에 할 일 (말풍선)
enum LampIntent {
  hit, // 보통 공격
  harden, // 갑옷을 굳혀요 (빈 갑주)
  slam, // 관문 무너뜨리기 (빈 갑주 큰 기술)
  charge, // 수레 돌진 (수레)
  root, // 뿌리 묶기 (고목)
  spore, // 잿빛 포자 (고목 · 독)
  counter, // 반격 자세 (근위대장)
  thrust, // 근위의 돌격 (근위대장 큰 기술)
  embers, // 잿불 비 (오르벤 1단계 큰 기술)
  steal, // 빛을 빼앗아요 (오르벤 2단계)
  devour, // 모든 빛을 삼켜요 (오르벤 3단계 세기)
}

enum LampEventKind {
  heroHit, // 내가 때림 (value = 피해)
  heroGuard,
  heroBuff, // 막는 스킬 · 버프
  heroPotion,
  heroBound, // 뿌리에 묶여 명령 못 함 (물약 · 정화만)
  freed, // 정화로 풀림
  armorBreak, // 굳은 갑옷이 깨짐 (+ 한 턴 멈춤)
  armorBlock, // 굳은 갑옷에 거의 막힘
  petHit,
  allyHit, // 동료 자동 공격 (text = 이름)
  allySkill, // 동료 스킬 (text = 「이름: 스킬」)
  allyHeal,
  addHit, // 바퀴 · 사제를 침
  addDown, // 바퀴 · 사제가 부서짐 · 쓰러짐
  addsCome, // 바퀴 조각 · 사제가 나옴
  counterHit, // 반격 자세에 걸림
  foeHit, // 보스 공격 (value = 받은 피해, text 에 누가)
  foeSpecial, // 큰 기술 (value = 받은 피해)
  foeStunned, // 보스가 한 턴 멈춤
  foeBuff, // 갑옷 굳힘 · 반격 자세 (효과만)
  stolen, // 빛을 빼앗김
  countdown, // 모든 빛을 삼켜요 (value = 남은 세기)
  phase, // 오르벤 다음 단계 (value = 단계)
  poison, // 독 피해
  allyDown, // 동료가 쉬러 감
  story, // 세라 · 테오 특별 대사
  foeDown,
  heroDown,
}

class LampEvent {
  const LampEvent(this.kind, {this.value = 0, this.text = '', this.big = false, this.who = -1});
  final LampEventKind kind;
  final int value;
  final String text;
  final bool big;

  /// 맞은 사람 (-1 = 나, 0 · 1 = 동료)
  final int who;
}

/// 턴제에 나오는 동료 하나 (3막 동료에서 만듦)
class LampAlly {
  LampAlly({
    required this.name,
    required this.maxHp,
    required this.attack,
    this.story,
    this.skill,
    this.crit = 0.05,
    this.every = LampTurnRules.allyEvery,
    this.light = false,
    this.priest = false,
  }) : hp = maxHp;

  final String name;
  final int maxHp;
  int hp;
  final int attack;

  /// 이야기 동료면 이름 (sera · teo · popo …)
  final String? story;
  final AllySkillInfo? skill;
  final double crit;

  /// 스킬이 차는 턴
  final int every;

  /// 빛 공격 (굳은 갑옷을 깸) · 사제 (정화)
  final bool light;
  final bool priest;

  /// 스킬까지 남은 턴 (0 = 준비됨)
  int wait = LampTurnRules.allyFirstWait;

  bool get down => hp <= 0;

  /// 스킬이 공격인지 (반격 자세에 걸리는지)
  bool get skillAttacks => skill != null && LampTurnRules.attackKinds.contains(skill!.kind);

  /// 스킬이 묶임 · 독을 푸는지
  bool get skillCleanses =>
      skill != null &&
      (story == StoryAlly.popo.name ||
          const {AllySkillKind.cleanse, AllySkillKind.healAll, AllySkillKind.miracle}.contains(skill!.kind));
}

/// 바퀴 조각 · 맹세단 사제
class LampAdd {
  LampAdd(this.priest, this.maxHp) : hp = maxHp;
  final bool priest;
  final int maxHp;
  int hp;
  bool get down => hp <= 0;
  String get name => priest ? '맹세단 사제' : '바퀴 조각';
  String get art => priest ? 'assets/images/monster_cultFlamePriest.webp' : 'assets/images/monster_cartWheel.webp';
}

class LampTurnRules {
  LampTurnRules._();

  static const int potionsPerFight = 3;
  static const int hintCount = 3;

  /// 동료 스킬: 몇 턴마다 · 처음엔 몇 턴 뒤
  static const int allyEvery = 3;
  static const int allyFirstWait = 2;

  // ───────────── 숫자 (숨김 · #438에서 맞춤)

  /// 보스 HP = 그 레벨 기준 공격 × 이 값 × 보스마다 × 지역마다
  static const double foeHpBase = 27;

  /// 보스 보통 공격 = 그 레벨 기준 최대 HP × 이 값 × 보스마다 (±10%)
  static const double foeHitBase = 0.3;

  /// 보스마다 HP · 공격
  static double bossHp(LampBoss b) => const [0.85, 0.62, 0.82, 0.7, 0.6][b.index];
  static double bossAtk(LampBoss b) => const [1.05, 0.9, 1.14, 0.93, 0.96][b.index];

  /// 지역마다 조금 더 (RegionRules.hpScale 과 같은 모양)
  static double regionScale(int region) => 1 + 0.08 * region;

  static const double skillMul = 1.7;
  static const double petMul = 0.35;
  static const double petAdultMul = 1.25;

  /// 동료 자동 공격 (동료 공격 대비)
  static const double allyAutoMul = 1.0;

  /// 보통 공격이 나를 칠 확률 (나머지는 동료)
  static const double hitHero = 0.65;

  static const double guardCut = 0.5;
  static const double guardMp = 0.08;

  /// 큰 기술을 막으면 ×
  static const double bigGuardCut = 0.3;

  /// 막는 스킬 · 동료 보호 (2턴)
  static const double wallCut = 0.45;
  static const int wallTurns = 2;

  /// 공격 버프 (동료 호령 등)
  static const double atkUp = 1.3;
  static const int buffTurns = 3;

  // 빈 갑주
  static const int hardenTurns = 2;
  static const double hardenTaken = 0.1;
  static const double slamPower = 2.4;

  // 수레
  static const double chargePower = 2.2;
  static const double chargePerWheel = 0.35;
  static const double wheelHp = 0.05;

  // 고목
  static const double sporeHit = 0.6;
  static const double rootPower = 1.5;
  static const int poisonTurns = 3;
  static const double poisonTick = 0.04;

  // 근위대장
  static const double counterPower = 2.0;
  static const double thrustPower = 2.4;

  /// 세라와 함께면 세라 스킬 ×
  static const double seraBoost = 1.25;

  // 오르벤
  static const double priestHp = 0.06;

  /// 사제가 있는 동안 오르벤이 받는 피해 ×
  static const double priestShield = 0.2;
  static const double embersPower = 1.8;

  /// 빼앗은 효과 하나마다 오르벤 회복 (최대 HP ×)
  static const double stealHeal = 0.04;
  static const int devourFrom = 3;
  static const double devourPower = 7.0;
  static const double devourGuardCut = 0.15;

  static const Set<AllySkillKind> attackKinds = {
    AllySkillKind.hit,
    AllySkillKind.hits,
    AllySkillKind.crit,
    AllySkillKind.stun,
    AllySkillKind.partyCount,
    AllySkillKind.lowHp,
    AllySkillKind.fullHp,
    AllySkillKind.element,
    AllySkillKind.weak,
    AllySkillKind.steal,
    AllySkillKind.poison,
    AllySkillKind.breakDef,
    AllySkillKind.oath,
  };

  static LampBoss? of(MonsterId m) => switch (m) {
        MonsterId.ashArmor => LampBoss.armor,
        MonsterId.ashCart => LampBoss.cart,
        MonsterId.ashElder => LampBoss.elder,
        MonsterId.ashCaptain => LampBoss.captain,
        MonsterId.orben || MonsterId.orbenAsh => LampBoss.orben,
        _ => null,
      };

  static MonsterId monster(LampBoss b) => const [
        MonsterId.ashArmor,
        MonsterId.ashCart,
        MonsterId.ashElder,
        MonsterId.ashCaptain,
        MonsterId.orben,
      ][b.index];

  static int foeMaxHp(LampBoss b, int level, int region) => math.max(
      1, (BattleRules.baselineAttack(level) * foeHpBase * bossHp(b) * regionScale(region)).round());
  static int foeHit(LampBoss b, int level, int region) => math.max(
      1,
      (BattleRules.baselineMaxHp(level) * foeHitBase * bossAtk(b) * (1 + (regionScale(region) - 1) / 2))
          .round());

  static bool big(LampIntent i) => i != LampIntent.hit;

  /// 말풍선 글 (짧게)
  static String intentLine(LampIntent i, LampBoss b) => switch (i) {
        LampIntent.hit => switch (b) {
            LampBoss.armor => '칼을 크게 휘둘러요.',
            LampBoss.cart => '짐을 내던져요.',
            LampBoss.elder => '가지로 후려쳐요.',
            LampBoss.captain => '창으로 찔러요.',
            LampBoss.orben => '잿불을 던져요.',
          },
        LampIntent.harden => '다음 턴: 갑옷을 굳혀요',
        LampIntent.slam => '다음 턴: 관문 무너뜨리기',
        LampIntent.charge => '다음 턴: 수레 돌진',
        LampIntent.root => '다음 턴: 뿌리로 묶어요',
        LampIntent.spore => '다음 턴: 잿빛 포자',
        LampIntent.counter => '반격 자세',
        LampIntent.thrust => '다음 턴: 근위의 돌격',
        LampIntent.embers => '다음 턴: 잿불 비',
        LampIntent.steal => '다음 턴: 빛을 빼앗아요',
        LampIntent.devour => '모든 빛을 삼켜요',
      };

  /// 말풍선 아래 한 줄
  static String intentTip(LampIntent i) => switch (i) {
        LampIntent.hit => '보통 공격',
        LampIntent.harden => '두 턴 동안 보통 공격이 거의 안 들어가요 · 스킬 칸 공격이나 빛으로 깨요',
        LampIntent.slam => '아주 센 내려찍기 · 방어로 크게 줄여요',
        LampIntent.charge => '아주 센 들이받기 · 방어로 크게 줄여요 · 뒤에 바퀴 조각',
        LampIntent.root => '막지 않으면 다음 턴 명령을 못 해요 · 방어',
        LampIntent.spore => '조금 아프고 독이 퍼져요',
        LampIntent.counter => '이번 턴에 공격하면 되받아쳐요 · 방어 · 물약 · 돕는 동료 스킬',
        LampIntent.thrust => '아주 센 돌격 · 방어로 크게 줄여요',
        LampIntent.embers => '넓게 쏟아지는 잿불 · 방어로 줄여요',
        LampIntent.steal => '좋은 효과를 훔쳐 가요 · 버프는 그다음 턴에',
        LampIntent.devour => '세기가 끝나면 아주 큰 피해 · 그 턴엔 방어',
      };
}

/// 등불 보스 한 판. 화면은 [act] 가 돌려준 걸음을 차례대로 보여 준다.
class LampTurn {
  LampTurn({
    required this.boss,
    required this.level,
    this.region = 0,
    required this.heroMaxHp,
    required int heroHp,
    required this.heroAttack,
    this.crit = 0,
    this.evade = 0,
    this.damageTaken = 1,
    this.dealMult = 1,
    required int mp,
    required this.mpMax,
    this.skills = const [],
    this.allies = const [],
    this.hasPet = false,
    this.petAdult = false,
    this.potions = const [],
    this.hints = false,
    math.Random? rng,
  })  : _rng = rng ?? math.Random(),
        hp = heroHp.clamp(0, heroMaxHp),
        mp = mp.clamp(0, math.max(0, mpMax)),
        foeMax = LampTurnRules.foeMaxHp(boss, level, region),
        _foeHit = LampTurnRules.foeHit(boss, level, region) {
    foeHp = foeMax;
    hintsLeft = hints ? LampTurnRules.hintCount : 0;
    if (boss == LampBoss.orben) {
      final ph = math.max(1, (foeMax * LampTurnRules.priestHp).round());
      adds.addAll([LampAdd(true, ph), LampAdd(true, ph)]);
    }
    intent = _plan(1);
  }

  final LampBoss boss;
  final int level;
  final int region;
  final int heroMaxHp;
  final int heroAttack;
  final double crit;
  final double evade;
  final double damageTaken;
  final double dealMult;
  final int mpMax;
  final List<AshTurnSkill> skills;
  final List<LampAlly> allies;
  final bool hasPet;
  final bool petAdult;
  final List<BattlePotion> potions;
  final bool hints;
  final math.Random _rng;

  final int foeMax;
  final int _foeHit;

  int hp;
  int mp;
  late int foeHp;
  int turn = 1;
  late LampIntent intent;
  late int hintsLeft;

  /// 바퀴 조각 · 사제
  final List<LampAdd> adds = [];
  List<LampAdd> get liveAdds => [for (final a in adds) if (!a.down) a];

  bool guarding = false;

  /// 막기 버프 (내 스킬 · 동료 보호) 남은 턴
  int wall = 0;

  /// 공격 버프 남은 턴
  int atkBuff = 0;

  /// 세라 「맹세의 방패」 남은 턴 (모두 대신 맞음)
  int taunt = 0;
  int tauntBy = -1;

  /// 굳은 갑옷 남은 턴 · 보스가 멈추는 턴
  int armor = 0;
  int stun = 0;

  /// 뿌리에 묶임 (이번 턴 물약 · 정화만) · 독 남은 턴
  bool bound = false;
  int poison = 0;

  /// 오르벤 단계 (1~3) · 모든 빛을 삼켜요 남은 세기 (0 = 없음)
  int phase = 1;
  int devour = 0;
  bool seraShieldUsed = false;

  /// 동료 「슬쩍하기 · 훔치기」를 썼으면 전리품 하나 더
  bool extraLoot = false;
  bool teoSpoke = false;
  bool seraSpoke = false;

  final Map<String, int> potionsUsed = {};
  int get potionsLeftThisFight =>
      LampTurnRules.potionsPerFight - potionsUsed.values.fold<int>(0, (a, b) => a + b);
  BattlePotion? get bestPotion {
    BattlePotion? best;
    for (final p in potions) {
      if (p.hpRatio <= 0) continue;
      if ((potionsUsed[p.key] ?? 0) >= p.count) continue;
      if (best == null || p.hpRatio > best.hpRatio) best = p;
    }
    return best;
  }

  bool get won => foeHp <= 0;
  bool get lost => hp <= 0;
  bool get isOver => won || lost;
  bool get bigNext => intent == LampIntent.devour ? devour <= 1 : LampTurnRules.big(intent);
  bool get withSera => allies.any((a) => a.story == StoryAlly.sera.name);
  bool get withTeo => allies.any((a) => a.story == StoryAlly.teo.name);

  /// 오르벤 그림 (단계마다)
  MonsterId get foeMonster => boss == LampBoss.orben && phase >= 2 ? MonsterId.orbenAsh : LampTurnRules.monster(boss);

  /// 이번 턴 초록 힌트 (처음 그 보스와 싸울 때 · 큰 기술 예고 세 번까지)
  Set<LampCmd> get hinted {
    if (hintsLeft <= 0 || isOver) return const {};
    final atkSkill = _skillCmd(attack: true);
    final Set<LampCmd> out = switch (intent) {
      LampIntent.harden => const {},
      LampIntent.slam || LampIntent.charge || LampIntent.root || LampIntent.thrust || LampIntent.embers ||
      LampIntent.devour when intent != LampIntent.devour || devour <= 1 =>
        {LampCmd.guard},
      LampIntent.counter => {
          LampCmd.guard,
          for (var i = 0; i < allies.length; i++)
            if (!allies[i].skillAttacks) i == 0 ? LampCmd.ally0 : LampCmd.ally1,
        },
      LampIntent.steal => {LampCmd.strike},
      _ => armor > 0 ? {atkSkill ?? LampCmd.guard} : bound ? {LampCmd.potion} : const {},
    };
    if (bound) {
      return {for (final c in [LampCmd.potion, LampCmd.skill1, LampCmd.skill2, LampCmd.ally0, LampCmd.ally1]) if (can(c)) c};
    }
    return {for (final c in out) if (can(c)) c};
  }

  LampCmd? _skillCmd({required bool attack}) {
    for (var i = 0; i < skills.length && i < 2; i++) {
      final c = i == 0 ? LampCmd.skill1 : LampCmd.skill2;
      if (skills[i].attack == attack && can(c)) return c;
    }
    return null;
  }

  AshTurnSkill? skillOf(LampCmd c) => switch (c) {
        LampCmd.skill1 => skills.isNotEmpty ? skills[0] : null,
        LampCmd.skill2 => skills.length > 1 ? skills[1] : null,
        _ => null,
      };

  LampAlly? allyOf(LampCmd c) => switch (c) {
        LampCmd.ally0 => allies.isNotEmpty ? allies[0] : null,
        LampCmd.ally1 => allies.length > 1 ? allies[1] : null,
        _ => null,
      };

  static bool _purify(AshTurnSkill s) => s.key == 'bookPurify';

  bool can(LampCmd c) {
    if (isOver) return false;
    switch (c) {
      case LampCmd.strike:
        return !bound;
      case LampCmd.guard:
        // 묶였을 땐 「버티기」 (아무것도 못 함)
        return true;
      case LampCmd.potion:
        return potionsLeftThisFight > 0 && bestPotion != null && hp < heroMaxHp;
      case LampCmd.skill1:
      case LampCmd.skill2:
        final s = skillOf(c);
        if (s == null || mp < s.mp) return false;
        return !bound || _purify(s);
      case LampCmd.ally0:
      case LampCmd.ally1:
        final a = allyOf(c);
        if (a == null || a.down || a.skill == null || a.wait > 0) return false;
        return !bound || a.skillCleanses;
    }
  }

  /// 동료 스킬이 준비됐는지 (금색 버튼)
  bool allyReady(int i) => i < allies.length && !allies[i].down && allies[i].skill != null && allies[i].wait <= 0;

  int _roll(int base) => math.max(1, (base * (0.9 + _rng.nextDouble() * 0.2)).round());

  /// 그 턴 보스가 할 일
  LampIntent _plan(int t) {
    switch (boss) {
      case LampBoss.armor:
        if (armor <= 0 && t % 5 == 2) return LampIntent.harden;
        if (t % 5 == 4) return LampIntent.slam;
      case LampBoss.cart:
        if (t % 4 == 2) return LampIntent.charge;
      case LampBoss.elder:
        if (t % 4 == 1 && t > 1) return LampIntent.root;
        if (t % 4 == 3) return LampIntent.spore;
      case LampBoss.captain:
        if (t % 4 == 2) return LampIntent.counter;
        if (t % 4 == 0) return LampIntent.thrust;
      case LampBoss.orben:
        if (phase == 3) return LampIntent.devour;
        if (phase == 2 && t % 3 == 0) return LampIntent.steal;
        if (phase == 1 && t % 4 == 3) return LampIntent.embers;
    }
    return LampIntent.hit;
  }

  /// 한 턴: 내 명령 → 펫 → 동료 둘 → 보스. 쓸 수 없는 명령이면 빈 목록
  List<LampEvent> act(LampCmd c) {
    if (!can(c)) return const [];
    final out = <LampEvent>[];
    if (hinted.isNotEmpty) hintsLeft--;
    guarding = false;
    final counterNow = intent == LampIntent.counter;
    var attacked = false;
    int? usedAlly;
    // ① 내 차례
    switch (c) {
      case LampCmd.strike:
        attacked = true;
        _hit(out, heroAttack * _buff, kind: LampEventKind.heroHit, text: '강타!');
      case LampCmd.skill1:
      case LampCmd.skill2:
        final s = skillOf(c)!;
        mp -= s.mp;
        if (_purify(s)) {
          _cleanse(out, '${s.name}! 묶임과 독이 풀렸어요.');
          if (s.attack) {
            attacked = true;
            _hit(out, heroAttack * _buff * LampTurnRules.skillMul, kind: LampEventKind.heroHit, text: '${s.name}!', breaks: true);
          }
        } else if (s.attack) {
          attacked = true;
          _hit(out, heroAttack * _buff * (LampTurnRules.skillMul + 0.3 * (s.power - 1).clamp(0, 2)),
              kind: LampEventKind.heroHit, text: '${s.name}!', breaks: true, big: true);
        } else {
          wall = LampTurnRules.wallTurns;
          out.add(LampEvent(LampEventKind.heroBuff, text: '${s.name}! 잠시 받는 피해가 크게 줄어요.'));
        }
      case LampCmd.guard when bound:
        out.add(const LampEvent(LampEventKind.heroBound, text: '뿌리에 묶여 움직이지 못했어요.'));
      case LampCmd.guard:
        guarding = true;
        if (mpMax > 0) mp = math.min(mpMax, mp + math.max(1, (mpMax * LampTurnRules.guardMp).round()));
        out.add(const LampEvent(LampEventKind.heroGuard, text: '방어 태세. 이번 턴 받는 피해가 줄어요.'));
      case LampCmd.potion:
        final p = bestPotion!;
        potionsUsed[p.key] = (potionsUsed[p.key] ?? 0) + 1;
        final v = math.min(heroMaxHp - hp, math.max(1, (heroMaxHp * p.hpRatio).round()));
        hp += v;
        out.add(LampEvent(LampEventKind.heroPotion, value: v, text: '${p.name}을(를) 마셨어요.'));
      case LampCmd.ally0:
      case LampCmd.ally1:
        final i = c == LampCmd.ally0 ? 0 : 1;
        usedAlly = i;
        attacked = _allySkill(out, i);
    }
    bound = false;
    if (counterNow && attacked && !won) {
      final d = _taken(_foeHit * LampTurnRules.counterPower);
      hp = math.max(0, hp - d);
      out.add(LampEvent(LampEventKind.counterHit, value: d, big: true, text: '반격! 근위대장이 크게 되받아쳤어요.'));
      if (lost) return out..add(const LampEvent(LampEventKind.heroDown));
    }
    if (_afterDamage(out)) return out;
    // ② 펫
    if (hasPet) {
      final d = _toFoe(_roll((heroAttack * LampTurnRules.petMul * (petAdult ? LampTurnRules.petAdultMul : 1)).round()));
      foeHp = math.max(0, foeHp - d);
      out.add(LampEvent(LampEventKind.petHit, value: d));
      if (_afterDamage(out)) return out;
    }
    // ③ 동료 자동 공격 (스킬을 쓴 동료 · 쉬는 동료는 빼고)
    for (var i = 0; i < allies.length; i++) {
      final a = allies[i];
      if (a.down || usedAlly == i) continue;
      final cr = _rng.nextDouble() < a.crit;
      _hit(out, a.attack * LampTurnRules.allyAutoMul * _buff * (cr ? 1.5 : 1),
          kind: LampEventKind.allyHit, text: a.name, who: i, addsFirst: true);
      if (_afterDamage(out)) return out;
    }
    // ④ 보스 차례
    _foeTurn(out);
    if (poison > 0 && !lost) {
      poison--;
      final d = math.max(1, (heroMaxHp * LampTurnRules.poisonTick).round());
      hp = math.max(0, hp - d);
      out.add(LampEvent(LampEventKind.poison, value: d, text: '잿빛 포자 독이 퍼져요.'));
    }
    if (wall > 0) wall--;
    if (atkBuff > 0) atkBuff--;
    if (taunt > 0) taunt--;
    for (final a in allies) {
      if (a.wait > 0) a.wait--;
    }
    if (lost) {
      out.add(const LampEvent(LampEventKind.heroDown));
      return out;
    }
    turn++;
    intent = _plan(turn);
    return out;
  }

  double get _buff => atkBuff > 0 ? LampTurnRules.atkUp : 1.0;

  /// 오르벤 단계가 넘어가거나 보스가 쓰러졌는지 (쓰러졌으면 true)
  bool _afterDamage(List<LampEvent> out) {
    if (won) {
      out.add(const LampEvent(LampEventKind.foeDown));
      return true;
    }
    if (boss == LampBoss.orben) {
      final want = foeHp <= foeMax / 3 ? 3 : foeHp <= foeMax * 2 / 3 ? 2 : 1;
      if (want > phase) {
        phase = want;
        for (final a in adds) {
          a.hp = 0;
        }
        out.add(LampEvent(LampEventKind.phase,
            value: phase,
            big: true,
            text: phase == 2 ? '오르벤이 잿빛을 두르고 일어서요!' : '오르벤이 모든 빛을 삼키려 해요!'));
        if (phase == 3) {
          devour = LampTurnRules.devourFrom + 1;
          if (withTeo && !teoSpoke) {
            teoSpoke = true;
            final i = allies.indexWhere((a) => a.story == StoryAlly.teo.name);
            if (!allies[i].down) allies[i].wait = 0;
            out.add(const LampEvent(LampEventKind.story, text: '테오: 「문은 제가 지켰습니다. 이번엔 빛을 지킬 차례입니다.」'));
          }
        }
      }
    }
    return false;
  }

  /// 오르벤 1단계: 사제가 있으면 보스가 받는 피해 ×
  int _toFoe(int d) {
    var x = d * dealMult;
    if (boss == LampBoss.orben && phase == 1 && liveAdds.isNotEmpty) x *= LampTurnRules.priestShield;
    return math.max(1, x.round());
  }

  /// 피해 하나. 바퀴 · 사제가 있으면 그쪽부터. 굳은 갑옷은 [breaks] 가 아니면 거의 안 들어감
  void _hit(List<LampEvent> out, double base,
      {required LampEventKind kind, String text = '', bool breaks = false, bool big = false, int who = -1, bool addsFirst = true}) {
    final cr = kind == LampEventKind.heroHit && _rng.nextDouble() < crit;
    var d = _roll((base * (cr ? 1.5 : 1)).round());
    final live = liveAdds;
    if (addsFirst && live.isNotEmpty) {
      final a = live.first;
      final dd = math.max(1, (d * dealMult).round());
      a.hp = math.max(0, a.hp - dd);
      out.add(LampEvent(LampEventKind.addHit, value: dd, who: who, text: a.name));
      if (a.down) out.add(LampEvent(LampEventKind.addDown, text: '${a.name}이(가) ${a.priest ? '쓰러졌어요' : '부서졌어요'}!'));
      return;
    }
    if (armor > 0) {
      if (breaks) {
        armor = 0;
        stun = 1;
        out.add(const LampEvent(LampEventKind.armorBreak, big: true, text: '갑옷에 금이 갔어요! 빈 갑주가 한 턴 멈춰요.'));
      } else {
        d = math.max(1, (d * LampTurnRules.hardenTaken).round());
        foeHp = math.max(0, foeHp - d);
        out.add(LampEvent(LampEventKind.armorBlock, value: d, who: who, text: '굳은 갑옷에 막혀요.'));
        return;
      }
    }
    final dd = _toFoe(d);
    foeHp = math.max(0, foeHp - dd);
    out.add(LampEvent(kind, value: dd, big: big || cr, who: who, text: cr && kind == LampEventKind.heroHit ? '치명타!' : text));
  }

  void _cleanse(List<LampEvent> out, String text) {
    bound = false;
    poison = 0;
    out.add(LampEvent(LampEventKind.freed, text: text));
  }

  /// 동료 스킬. 공격이면 true
  bool _allySkill(List<LampEvent> out, int i) {
    final a = allies[i];
    final s = a.skill!;
    a.wait = a.every;
    final sera = a.story == StoryAlly.sera.name && boss == LampBoss.captain;
    final pw = s.power * (sera ? LampTurnRules.seraBoost : 1);
    out.add(LampEvent(LampEventKind.allySkill, who: i, big: true, text: '${a.name}: 「${s.name}」!'));
    if (sera && !seraSpoke) {
      seraSpoke = true;
      out.add(const LampEvent(LampEventKind.story, text: '세라: 「대장님, 그 창은 제가 받겠습니다. 근위대의 맹세는 끝나지 않았습니다.」'));
    }
    if (a.skillCleanses && (bound || poison > 0)) _cleanse(out, '${a.name}이(가) 묶임과 독을 풀어 줬어요.');
    final light = a.light || s.kind == AllySkillKind.lamp;
    switch (s.kind) {
      case AllySkillKind.hit:
      case AllySkillKind.crit:
      case AllySkillKind.element:
      case AllySkillKind.weak:
      case AllySkillKind.lowHp:
      case AllySkillKind.fullHp:
      case AllySkillKind.steal:
      case AllySkillKind.breakDef:
        if (s.kind == AllySkillKind.steal) extraLoot = true;
        _hit(out, a.attack * pw * _buff, kind: LampEventKind.allyHit, text: a.name, who: i, breaks: light, big: true);
        return true;
      case AllySkillKind.hits:
      case AllySkillKind.partyCount:
        final n = s.kind == AllySkillKind.partyCount ? allies.where((x) => !x.down).length + 1 : s.hits;
        for (var k = 0; k < n && !won; k++) {
          _hit(out, a.attack * pw * _buff, kind: LampEventKind.allyHit, text: a.name, who: i, breaks: light);
        }
        return true;
      case AllySkillKind.stun:
        _hit(out, a.attack * pw * _buff, kind: LampEventKind.allyHit, text: a.name, who: i, big: true);
        stun = 1;
        return true;
      case AllySkillKind.poison:
        _hit(out, a.attack * 1.5 * _buff, kind: LampEventKind.allyHit, text: a.name, who: i);
        return true;
      case AllySkillKind.oath:
        wall = LampTurnRules.wallTurns;
        out.add(LampEvent(LampEventKind.heroBuff, who: i, text: '${a.name}이(가) 모두에게 보호막을 둘렀어요.'));
        _hit(out, a.attack * 2.0 * (sera ? LampTurnRules.seraBoost : 1) * _buff,
            kind: LampEventKind.allyHit, text: a.name, who: i, breaks: true, big: true);
        return true;
      case AllySkillKind.partyAtk:
      case AllySkillKind.partyNext:
      case AllySkillKind.rally:
      case AllySkillKind.selfAtk:
      case AllySkillKind.lamp:
        atkBuff = LampTurnRules.buffTurns;
        out.add(LampEvent(LampEventKind.heroBuff, who: i, text: '${a.name} 덕분에 잠시 공격이 세져요.'));
        return false;
      case AllySkillKind.partyDef:
      case AllySkillKind.guardSelf:
      case AllySkillKind.barrier:
        wall = LampTurnRules.wallTurns;
        out.add(LampEvent(LampEventKind.heroBuff, who: i, text: '${a.name} 덕분에 잠시 받는 피해가 줄어요.'));
        return false;
      case AllySkillKind.taunt:
        taunt = LampTurnRules.wallTurns;
        tauntBy = i;
        out.add(LampEvent(LampEventKind.heroBuff, who: i, text: '${a.name}이(가) 앞에 서서 대신 맞아요.'));
        return false;
      case AllySkillKind.healOne:
      case AllySkillKind.healAll:
      case AllySkillKind.regen:
      case AllySkillKind.miracle:
      case AllySkillKind.cleanse:
        final r = s.kind == AllySkillKind.cleanse ? 0.12 : math.max(0.2, pw * (s.kind == AllySkillKind.regen ? 4 : 1));
        final v = math.min(heroMaxHp - hp, (heroMaxHp * r).round());
        hp += v;
        for (final x in allies) {
          if (s.kind == AllySkillKind.healOne) break;
          if (x.down && s.kind != AllySkillKind.miracle) continue;
          x.hp = math.min(x.maxHp, x.hp + (x.maxHp * r).round());
        }
        out.add(LampEvent(LampEventKind.allyHeal, value: v, who: i, text: '${a.name}이(가) 모두를 돌봐요.'));
        return false;
    }
  }

  int _taken(double raw, {bool big = false, double bigCut = LampTurnRules.bigGuardCut}) {
    var m = damageTaken;
    if (guarding) m *= big ? bigCut : LampTurnRules.guardCut;
    if (wall > 0) m *= LampTurnRules.wallCut;
    return math.max(1, (_roll(raw.round()) * m).round());
  }

  /// 보통 공격 (나 65% · 동료 · 맹세의 방패면 그 동료)
  void _normalHit(List<LampEvent> out, {double power = 1}) {
    final live = [for (var i = 0; i < allies.length; i++) if (!allies[i].down) i];
    var who = -1;
    if (taunt > 0 && tauntBy >= 0 && !allies[tauntBy].down) {
      who = tauntBy;
    } else if (live.isNotEmpty && _rng.nextDouble() >= LampTurnRules.hitHero) {
      who = live[_rng.nextInt(live.length)];
    }
    if (who < 0) {
      if (_rng.nextDouble() < evade) {
        out.add(const LampEvent(LampEventKind.foeHit, value: 0, text: '피했어요!'));
        return;
      }
      final d = _taken(_foeHit * power);
      hp = math.max(0, hp - d);
      out.add(LampEvent(LampEventKind.foeHit, value: d));
      return;
    }
    final a = allies[who];
    final d = math.max(1, (_roll((_foeHit * power).round()) * (taunt > 0 ? 0.5 : 1) * (wall > 0 ? LampTurnRules.wallCut : 1)).round());
    a.hp = math.max(0, a.hp - d);
    out.add(LampEvent(LampEventKind.foeHit, value: d, who: who, text: a.name));
    if (a.down) out.add(LampEvent(LampEventKind.allyDown, who: who, text: '${a.name}이(가) 지쳐 이번 싸움은 쉬어요.'));
  }

  void _big(List<LampEvent> out, double power, String hitText, String guardText,
      {double cut = LampTurnRules.bigGuardCut}) {
    final blocked = guarding;
    final d = _taken(_foeHit * power, big: true, bigCut: cut);
    hp = math.max(0, hp - d);
    out.add(LampEvent(LampEventKind.foeSpecial, value: d, big: !blocked, text: blocked ? guardText : hitText));
  }

  void _foeTurn(List<LampEvent> out) {
    final i = intent;
    if (armor > 0) armor--;
    if (stun > 0) {
      stun = 0;
      out.add(const LampEvent(LampEventKind.foeStunned, text: '보스가 한 턴 멈췄어요.'));
      if (i == LampIntent.devour && devour > 0) devour = math.min(LampTurnRules.devourFrom, devour + 1);
      return;
    }
    switch (i) {
      case LampIntent.hit:
        _normalHit(out);
      case LampIntent.harden:
        armor = LampTurnRules.hardenTurns;
        out.add(const LampEvent(LampEventKind.foeBuff, text: '빈 갑주가 갑옷을 굳혔어요! 스킬로 깨요.'));
      case LampIntent.slam:
        _big(out, LampTurnRules.slamPower, '관문 무너뜨리기! 크게 맞았어요.', '방어로 내려찍기를 버텼어요!');
      case LampIntent.charge:
        final wheels = liveAdds.length;
        _big(out, LampTurnRules.chargePower + LampTurnRules.chargePerWheel * wheels,
            wheels > 0 ? '바퀴 조각까지 실은 수레 돌진! 크게 맞았어요.' : '수레 돌진! 크게 맞았어요.', '방어로 돌진을 막았어요!');
        final hpW = math.max(1, (foeMax * LampTurnRules.wheelHp).round());
        adds
          ..removeWhere((a) => a.down)
          ..addAll([LampAdd(false, hpW), LampAdd(false, hpW)]);
        out.add(const LampEvent(LampEventKind.addsCome, text: '부서진 바퀴 조각 둘이 굴러 나와요.'));
      case LampIntent.root:
        if (guarding || wall > 0) {
          out.add(const LampEvent(LampEventKind.foeBuff, text: '방어 태세로 뿌리를 뿌리쳤어요!'));
        } else {
          bound = true;
          final d = _taken(_foeHit * LampTurnRules.rootPower);
          hp = math.max(0, hp - d);
          out.add(LampEvent(LampEventKind.heroBound, value: d, big: true, text: '뿌리에 묶였어요! 다음 턴은 물약이나 정화만 돼요.'));
        }
      case LampIntent.spore:
        _normalHit(out, power: LampTurnRules.sporeHit);
        poison = LampTurnRules.poisonTurns;
        out.add(const LampEvent(LampEventKind.foeBuff, text: '잿빛 포자가 흩날려요. 독이 퍼졌어요.'));
      case LampIntent.counter:
        out.add(const LampEvent(LampEventKind.foeBuff, text: '근위대장이 자세를 풀어요.'));
      case LampIntent.thrust:
        _big(out, LampTurnRules.thrustPower, '근위의 돌격! 크게 맞았어요.', '방어로 돌격을 받아 냈어요!');
      case LampIntent.embers:
        _big(out, LampTurnRules.embersPower, '잿불 비가 쏟아져요!', '방어로 잿불을 막았어요!', cut: LampTurnRules.guardCut);
      case LampIntent.steal:
        final had = [if (wall > 0) '보호', if (atkBuff > 0) '공격 버프', if (taunt > 0) '맹세의 방패'];
        wall = 0;
        atkBuff = 0;
        taunt = 0;
        if (had.isEmpty) {
          out.add(const LampEvent(LampEventKind.stolen, text: '빼앗을 빛이 없어 오르벤이 흔들려요.'));
          _normalHit(out, power: 0.6);
        } else {
          final v = math.min(foeMax - foeHp, (foeMax * LampTurnRules.stealHeal * had.length).round());
          foeHp += v;
          out.add(LampEvent(LampEventKind.stolen, value: v, big: true, text: '오르벤이 ${had.join(' · ')}을(를) 빼앗았어요!'));
        }
      case LampIntent.devour:
        devour--;
        if (devour > 0) {
          out.add(LampEvent(LampEventKind.countdown, value: devour, text: '모든 빛을 삼켜요… $devour'));
          _normalHit(out, power: 0.6);
          return;
        }
        final si = allies.indexWhere((a) => a.story == StoryAlly.sera.name && !a.down);
        if (si >= 0 && !seraShieldUsed) {
          seraShieldUsed = true;
          out.add(const LampEvent(LampEventKind.story, big: true, text: '세라: 「맹세의 방패!」 세라가 모든 빛을 대신 막아 냈어요.'));
          allies[si].hp = math.max(1, allies[si].hp ~/ 2);
        } else {
          _big(out, LampTurnRules.devourPower, '모든 빛이 삼켜졌어요! 아주 크게 맞았어요.', '방어로 간신히 버텼어요!',
              cut: LampTurnRules.devourGuardCut);
          for (final a in allies) {
            if (a.down) continue;
            a.hp = math.max(0, a.hp - (a.maxHp * (guarding ? 0.15 : 0.4)).round());
            if (a.down) out.add(LampEvent(LampEventKind.allyDown, text: '${a.name}이(가) 지쳐 이번 싸움은 쉬어요.'));
          }
        }
        devour = LampTurnRules.devourFrom + 1;
    }
  }
}
