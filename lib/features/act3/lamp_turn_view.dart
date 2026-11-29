import 'dart:math' as math;

import 'package:flutter/material.dart' hide Element;

import '../../app_controller.dart';
import '../../core/format.dart';
import '../../core/rules/rules.dart';
import '../../theme/app_colors.dart';
import '../../theme/ornaments.dart';
import '../battle/battle_view.dart' show HeroSprite, HeroPose, MonsterPicture;
import '../jobs/skill_icon.dart' show SkillArt;
import '../pets/pet_art.dart';
import 'act3_screen.dart' show AllyFace;

/// 묶음 87 #439: 3막 등불 보스 턴제 화면 (하이랜드 수호자 턴제 화면을 바탕으로).
/// 위: 보스 이름 · HP 막대 · 상태 → 무대(보스 · 말풍선 · 바퀴 · 사제 · 나 · 펫 · 동료 둘) →
/// 한 줄 소식 → 내 HP · MP · 동료 둘 → 명령 6칸 + 동료 스킬 2칸(차면 금색).
class LampTurnView extends StatefulWidget {
  const LampTurnView({
    super.key,
    required this.controller,
    required this.turn,
    required this.onFinished,
    this.background,
    this.fast = false,
    this.stepDelay = const Duration(milliseconds: 480),
  });

  final AppController controller;
  final LampTurn turn;
  final VoidCallback onFinished;
  final String? background;
  final bool fast;
  final Duration stepDelay;

  @override
  State<LampTurnView> createState() => _LampTurnViewState();
}

class _LampTurnViewState extends State<LampTurnView> {
  LampTurn get t => widget.turn;
  AppController get c => widget.controller;

  /// 동료 그림 (이야기 동료는 그 그림, 아니면 파티의 같은 자리 동료)
  late final List<({String? art, String? face, int color})> _looks = [
    for (var i = 0; i < t.allies.length; i++)
      if (t.allies[i].story case final s?)
        (
          art: Act3Rules.story(StoryAlly.values.byName(s)).image,
          face: Act3Rules.story(StoryAlly.values.byName(s)).face,
          color: 0xFFE8C77A
        )
      else if (i < c.partyAllies.length)
        c.allyLook(c.partyAllies[i])
      else
        (art: null, face: null, color: 0xFF9AA6D8),
  ];

  bool _busy = false;
  String _log = '';

  bool _heroLunge = false;
  bool _heroHurt = false;
  bool _petLunge = false;
  int _allyLunge = -1;
  int _allyHurt = -1;
  bool _foeFlash = false;
  bool _shake = false;
  bool _redFlash = false;
  bool _guardFx = false;
  bool _crackFx = false;
  bool _stealFx = false;
  bool _hitFx = false;
  final List<_Float> _floats = [];
  int _floatId = 0;

  Duration get _d => widget.fast ? Duration(milliseconds: widget.stepDelay.inMilliseconds ~/ 2) : widget.stepDelay;

  String get _foeName => Monsters.info(LampTurnRules.monster(t.boss)).name;

  @override
  void initState() {
    super.initState();
    _log = '$_foeName${josa(_foeName, '이/가').substring(_foeName.length)} 등불 앞을 막아섰어요. 말풍선을 보고 명령을 골라요.';
  }

  Future<void> _wait([double k = 1]) => Future<void>.delayed(Duration(milliseconds: (_d.inMilliseconds * k).round()));

  void _float(String text, {required int at, Color color = Colors.white, bool big = false}) {
    final id = _floatId++;
    setState(() => _floats.add(_Float(id, text, at, color, big)));
    Future<void>.delayed(const Duration(milliseconds: 900), () {
      if (mounted) setState(() => _floats.removeWhere((f) => f.id == id));
    });
  }

  Future<void> _go(LampCmd cmd) async {
    if (_busy || !t.can(cmd)) return;
    setState(() => _busy = true);
    final skill = t.skillOf(cmd);
    if (skill != null) {
      final s = JobRules.parseSkill(skill.key);
      if (s != null) await c.payBattleSkill(s);
    }
    final events = t.act(cmd);
    for (final e in events) {
      if (!mounted) return;
      await _show(e);
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (t.isOver) {
      await _wait(1.4);
      if (mounted) widget.onFinished();
    }
  }

  /// 0 = 보스 · 1 = 나 · 2 · 3 = 동료 · 4 = 바퀴/사제
  Future<void> _hitFoe(LampEvent e, {bool pet = false, int ally = -1, bool add = false}) async {
    setState(() {
      if (pet) {
        _petLunge = true;
      } else if (ally >= 0) {
        _allyLunge = ally;
      } else {
        _heroLunge = true;
      }
    });
    await _wait(0.3);
    setState(() {
      _foeFlash = !add;
      _hitFx = !add;
      _shake = e.big;
      if (e.kind == LampEventKind.heroHit || e.kind == LampEventKind.armorBlock) _log = e.text;
    });
    _float('${e.value}',
        at: add ? 4 : 0,
        big: e.big,
        color: pet
            ? const Color(0xFF9FE0FF)
            : ally >= 0
                ? const Color(0xFFFFE08A)
                : Colors.white);
    await _wait(0.3);
    setState(() {
      _foeFlash = false;
      _hitFx = false;
      _shake = false;
      _heroLunge = false;
      _petLunge = false;
      _allyLunge = -1;
    });
  }

  Future<void> _show(LampEvent e) async {
    switch (e.kind) {
      case LampEventKind.heroHit:
        await _hitFoe(e);
      case LampEventKind.petHit:
        await _hitFoe(e, pet: true);
      case LampEventKind.allyHit:
        await _hitFoe(e, ally: e.who);
      case LampEventKind.armorBlock:
        await _hitFoe(e, ally: e.who);
      case LampEventKind.addHit:
        await _hitFoe(e, ally: e.who, add: true);
      case LampEventKind.addDown:
      case LampEventKind.addsCome:
      case LampEventKind.foeBuff:
      case LampEventKind.foeStunned:
      case LampEventKind.story:
      case LampEventKind.allyDown:
        setState(() => _log = e.text);
        await _wait(e.kind == LampEventKind.story ? 1.6 : 0.5);
      case LampEventKind.allySkill:
        setState(() {
          _allyLunge = e.who;
          _log = e.text;
        });
        await _wait(0.6);
        setState(() => _allyLunge = -1);
      case LampEventKind.allyHeal:
        _float('+${e.value}', at: 1, color: const Color(0xFF8DFFA8));
        setState(() => _log = e.text);
      case LampEventKind.armorBreak:
        setState(() {
          _crackFx = true;
          _shake = true;
          _log = e.text;
        });
        await _wait(0.9);
        setState(() {
          _crackFx = false;
          _shake = false;
        });
      case LampEventKind.heroGuard:
      case LampEventKind.heroBuff:
        setState(() {
          _guardFx = true;
          _log = e.text;
        });
      case LampEventKind.heroPotion:
        _float('+${e.value}', at: 1, color: const Color(0xFF8DFFA8));
        setState(() => _log = e.text);
      case LampEventKind.freed:
        setState(() => _log = e.text);
      case LampEventKind.heroBound:
        setState(() {
          _log = e.text;
          _heroHurt = e.value > 0;
        });
        if (e.value > 0) _float('-${e.value}', at: 1, color: const Color(0xFFFF8A8A), big: true);
        await _wait(0.5);
        setState(() => _heroHurt = false);
      case LampEventKind.counterHit:
      case LampEventKind.foeSpecial:
        setState(() {
          _redFlash = e.value > 0 && e.big;
          _shake = e.big;
          _log = e.text;
        });
        if (e.value > 0) {
          setState(() => _heroHurt = true);
          _float('-${e.value}', at: 1, color: const Color(0xFFFF8A8A), big: e.big);
        }
        await _wait(0.5);
        setState(() {
          _redFlash = false;
          _shake = false;
          _heroHurt = false;
        });
      case LampEventKind.foeHit:
        await _wait(0.25);
        final who = e.who < 0 ? 1 : 2 + e.who;
        setState(() {
          if (e.who < 0) {
            _heroHurt = e.value > 0;
          } else {
            _allyHurt = e.who;
          }
          if (e.value == 0) _log = e.text;
        });
        _float(e.value > 0 ? '-${e.value}' : '피함', at: who, color: const Color(0xFFFF8A8A));
        await _wait(0.3);
        setState(() {
          _heroHurt = false;
          _allyHurt = -1;
        });
      case LampEventKind.poison:
        _float('-${e.value}', at: 1, color: const Color(0xFFB98CFF));
        setState(() => _log = e.text);
      case LampEventKind.stolen:
        setState(() {
          _stealFx = true;
          _guardFx = false;
          _log = e.text;
        });
        if (e.value > 0) _float('+${e.value}', at: 0, color: const Color(0xFFFFE680), big: true);
        await _wait(0.9);
        setState(() => _stealFx = false);
      case LampEventKind.countdown:
        setState(() {
          _foeFlash = true;
          _log = e.text;
        });
        await _wait(0.4);
        setState(() => _foeFlash = false);
      case LampEventKind.phase:
        setState(() {
          _shake = true;
          _redFlash = true;
          _log = e.text;
        });
        await _wait(0.8);
        setState(() {
          _shake = false;
          _redFlash = false;
        });
      case LampEventKind.foeDown:
        setState(() => _log = '$_foeName${josa(_foeName, '을/를').substring(_foeName.length)} 쓰러뜨렸어요! 등불을 켜러 가요.');
      case LampEventKind.heroDown:
        setState(() => _log = '쓰러졌어요…');
    }
    await _wait(0.45);
    if (mounted && !t.guarding && t.wall <= 0) setState(() => _guardFx = false);
  }

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _top(),
      const SizedBox(height: 6),
      Expanded(child: _stage()),
      const SizedBox(height: 4),
      Container(
        key: const Key('lampTurnLog'),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        constraints: const BoxConstraints(minHeight: 30),
        decoration: BoxDecoration(color: const Color(0x33000000), borderRadius: BorderRadius.circular(8)),
        child: KText(_log, maxLines: 2, style: const TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
      ),
      const SizedBox(height: 6),
      _bars(),
      const SizedBox(height: 6),
      _commands(),
    ]);
  }

  Widget _chip(String text, Color color, Key key) => Container(
        key: key,
        margin: const EdgeInsets.only(right: 4, top: 4),
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
        decoration: BoxDecoration(
          color: const Color(0xCC0E0C22),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withValues(alpha: 0.7)),
        ),
        child: Text(text, style: TextStyle(color: color, fontSize: 10.5, fontWeight: FontWeight.w700)),
      );

  Widget _top() {
    final ratio = t.foeMax <= 0 ? 0.0 : t.foeHp / t.foeMax;
    const bad = Color(0xFFFFA79C);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: Text(_foeName, style: AppText.title(17, color: AppColors.goldBright))),
        if (t.boss == LampBoss.orben)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Text('${t.phase}단계', key: const Key('lampPhase'), style: AppText.title(13, color: const Color(0xFFFF9E7A))),
          ),
        Text('${t.turn}턴', key: const Key('lampTurnNo'), style: AppText.title(14, color: AppColors.text)),
      ]),
      const SizedBox(height: 4),
      ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: LinearProgressIndicator(
          key: const Key('lampFoeHp'),
          value: ratio.clamp(0.0, 1.0),
          minHeight: 10,
          backgroundColor: const Color(0x66000000),
          valueColor: const AlwaysStoppedAnimation(Color(0xFFE0574F)),
        ),
      ),
      Wrap(children: [
        if (t.armor > 0) _chip('굳은 갑옷', const Color(0xFFC9C3E0), const Key('lampArmorChip')),
        if (t.intent == LampIntent.counter && !t.isOver) _chip('반격 자세', bad, const Key('lampCounterChip')),
        if (t.devour > 0) _chip('삼키기까지 ${math.max(0, t.devour - 1)}', bad, const Key('lampCountChip')),
        if (t.stun > 0) _chip('멈춤', const Color(0xFFA8E6FF), const Key('lampStunChip')),
        if (t.bound) _chip('나: 묶임', bad, const Key('lampBoundChip')),
        if (t.poison > 0) _chip('나: 독 ${t.poison}턴', const Color(0xFFB98CFF), const Key('lampPoisonChip')),
        if (t.wall > 0) _chip('나: 보호 ${t.wall}턴', const Color(0xFF9FE0FF), const Key('lampWallChip')),
        if (t.atkBuff > 0) _chip('공격 세짐 ${t.atkBuff}턴', AppColors.goldBright, const Key('lampAtkChip')),
        if (t.taunt > 0) _chip('맹세의 방패', AppColors.goldBright, const Key('lampTauntChip')),
      ]),
    ]);
  }

  String get _sayLine {
    if (t.intent == LampIntent.devour) {
      return t.devour <= 1 ? '지금: 모든 빛을 삼켜요!' : '모든 빛을 삼켜요 · ${t.devour - 1}';
    }
    return LampTurnRules.intentLine(t.intent, t.boss);
  }

  Widget _stage() {
    final pet = c.companionPet;
    final big = t.bigNext;
    final final3 = t.boss == LampBoss.orben && t.phase >= 3;
    return LayoutBuilder(builder: (context, box) {
      final h = box.maxHeight;
      final w = box.maxWidth;
      final foeSize = math.min(w * 0.5, h * 0.56);
      final adds = t.adds;
      Widget foeArt() => final3
          ? Image.asset('assets/images/monster_orbenFinal.webp',
              key: const Key('lampFoeFinal'),
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => MonsterPicture(monster: t.foeMonster, size: foeSize))
          : MonsterPicture(key: const Key('lampFoe'), monster: t.foeMonster, size: foeSize);
      return AnimatedSlide(
        offset: _shake ? const Offset(0.012, 0) : Offset.zero,
        duration: const Duration(milliseconds: 60),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Stack(fit: StackFit.expand, children: [
            Image.asset(widget.background ?? Act3Rules.fallbackBackground,
                fit: BoxFit.cover, errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0xFF1B1A33))),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x22000000), Color(0xBB0D0B22)],
                  stops: [0.45, 1],
                ),
              ),
            ),
            // 보스
            Positioned(
              right: w * 0.03,
              top: h * 0.05,
              width: foeSize,
              height: foeSize,
              child: AnimatedOpacity(
                opacity: t.won ? 0.35 : 1,
                duration: const Duration(milliseconds: 400),
                child: DecoratedBox(
                  key: final3 ? const Key('lampFinalGlow') : null,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: final3
                        ? const [BoxShadow(color: Color(0x55FF3A1F), blurRadius: 60, spreadRadius: -10)]
                        : null,
                  ),
                  child: ColorFiltered(
                    colorFilter: _foeFlash
                        ? const ColorFilter.mode(Color(0xCCFFFFFF), BlendMode.srcATop)
                        : t.armor > 0
                            ? const ColorFilter.mode(Color(0x55B8B0D8), BlendMode.srcATop)
                            : const ColorFilter.mode(Color(0x00000000), BlendMode.srcATop),
                    child: Stack(fit: StackFit.expand, children: [
                      foeArt(),
                      if (t.armor > 0 && !_crackFx)
                        Image.asset('assets/images/fx_armorHarden.webp',
                            key: const Key('lampArmorFx'), fit: BoxFit.contain, errorBuilder: (_, __, ___) => const SizedBox()),
                      if (_crackFx)
                        Image.asset('assets/images/fx_armorCrack.webp',
                            key: const Key('lampCrackFx'), fit: BoxFit.contain, errorBuilder: (_, __, ___) => const SizedBox()),
                      if (_stealFx)
                        Image.asset('assets/images/fx_lightSteal.webp',
                            key: const Key('lampStealFx'), fit: BoxFit.contain, errorBuilder: (_, __, ___) => const SizedBox()),
                      if (_hitFx)
                        Image.asset('assets/images/fx_hit_dark.webp',
                            fit: BoxFit.contain, errorBuilder: (_, __, ___) => const SizedBox()),
                    ]),
                  ),
                ),
              ),
            ),
            // 바퀴 조각 · 맹세단 사제 (보스 왼쪽 아래)
            if (t.liveAdds.isNotEmpty)
              Positioned(
                right: w * 0.04,
                top: h * 0.05 + foeSize * 0.9,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  for (var i = 0; i < adds.length; i++)
                    if (!adds[i].down)
                      Padding(
                        padding: const EdgeInsets.only(right: 4),
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          Image.asset(adds[i].art,
                              key: Key('lampAdd_$i'),
                              width: 52,
                              height: 52,
                              errorBuilder: (_, __, ___) => const Icon(Icons.circle, color: AppColors.textMuted)),
                          SizedBox(
                            width: 44,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(3),
                              child: LinearProgressIndicator(
                                value: adds[i].hp / adds[i].maxHp,
                                minHeight: 4,
                                backgroundColor: const Color(0x66000000),
                                valueColor: const AlwaysStoppedAnimation(Color(0xFFE0574F)),
                              ),
                            ),
                          ),
                        ]),
                      ),
                ]),
              ),
            // 말풍선 (다음 턴에 할 일, 큰 기술은 붉게)
            if (!t.isOver)
              Positioned(
                left: 10,
                top: 10,
                width: math.min(210, w * 0.5),
                child: AnimatedContainer(
                  key: Key(big ? 'lampSayWarn' : 'lampSay'),
                  duration: const Duration(milliseconds: 250),
                  padding: const EdgeInsets.fromLTRB(10, 7, 10, 8),
                  decoration: BoxDecoration(
                    color: big ? const Color(0xDD5A1A0A) : const Color(0xCC1C1A44),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: big ? const Color(0xFFFF5A1F) : AppColors.gold, width: big ? 2 : 1.2),
                    boxShadow: big ? const [BoxShadow(color: Color(0x88FF5A4E), blurRadius: 12)] : null,
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    KText(_sayLine,
                        key: const Key('lampIntent'),
                        style: AppText.title(13, color: big ? const Color(0xFFFFD7B8) : AppColors.text).copyWith(height: 1.4)),
                    const SizedBox(height: 2),
                    KText(LampTurnRules.intentTip(t.intent),
                        style: TextStyle(
                            color: big ? const Color(0xFFFFB27A) : AppColors.textMuted,
                            fontSize: 10.5,
                            fontWeight: big ? FontWeight.w800 : FontWeight.w500)),
                  ]),
                ),
              ),
            // 동료 둘 (뒤쪽)
            for (var i = 0; i < t.allies.length && i < _looks.length; i++)
              AnimatedPositioned(
                duration: const Duration(milliseconds: 180),
                left: (_allyLunge == i ? w * 0.36 : w * (0.27 + 0.13 * i)),
                bottom: (_allyLunge == i ? h * 0.2 : h * (0.2 + 0.06 * i)),
                width: math.min(78, w * 0.19),
                height: math.min(100, h * 0.3),
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 300),
                  opacity: t.allies[i].down ? 0.3 : 1,
                  child: AnimatedSlide(
                    offset: _allyHurt == i ? const Offset(-0.08, 0) : Offset.zero,
                    duration: const Duration(milliseconds: 80),
                    child: _looks[i].art == null
                        ? AllyFace(look: _looks[i], size: 56)
                        : Image.asset(_looks[i].art!,
                            key: Key('lampAlly_$i'),
                            fit: BoxFit.contain,
                            errorBuilder: (_, __, ___) => AllyFace(look: _looks[i], size: 56)),
                  ),
                ),
              ),
            // 나
            AnimatedPositioned(
              duration: const Duration(milliseconds: 180),
              left: _heroLunge ? w * 0.3 : w * 0.03,
              bottom: _heroLunge ? h * 0.1 : 4,
              width: math.min(120, w * 0.28),
              height: math.min(160, h * 0.46),
              child: AnimatedSlide(
                offset: _heroHurt ? const Offset(-0.06, 0) : Offset.zero,
                duration: const Duration(milliseconds: 80),
                child: Stack(fit: StackFit.expand, clipBehavior: Clip.none, children: [
                  if (t.bound)
                    Positioned(
                      left: -10,
                      right: -10,
                      bottom: -6,
                      height: 70,
                      child: Image.asset('assets/images/fx_rootBind.webp',
                          key: const Key('lampRootFx'), fit: BoxFit.contain, errorBuilder: (_, __, ___) => const SizedBox()),
                    ),
                  HeroSprite(
                      look: c.profile.look,
                      pose: _heroLunge ? HeroPose.attack : HeroPose.idle,
                      t: _heroLunge ? 0.6 : 0,
                      job: c.heroJobArt),
                  if (_guardFx || t.wall > 0)
                    Opacity(
                      opacity: 0.8,
                      child: Image.asset('assets/images/fx_guard.webp',
                          key: const Key('lampGuardFx'), fit: BoxFit.contain, errorBuilder: (_, __, ___) => const SizedBox()),
                    ),
                ]),
              ),
            ),
            if (pet != null)
              AnimatedPositioned(
                duration: const Duration(milliseconds: 200),
                left: _petLunge ? w * 0.46 : w * 0.2,
                bottom: _petLunge ? h * 0.2 : 2,
                width: 52,
                height: 52,
                child: PetArt.of(pet, key: const Key('lampPet'), size: 52),
              ),
            for (final f in _floats)
              _FloatNum(
                key: ValueKey('float${f.id}'),
                f: f,
                left: switch (f.at) {
                  0 => w * 0.62,
                  1 => w * 0.1,
                  2 => w * 0.28,
                  3 => w * 0.41,
                  _ => w * 0.4,
                },
                top: switch (f.at) {
                  0 => h * 0.22,
                  4 => h * 0.42,
                  _ => h * 0.5,
                },
              ),
            if (_redFlash) const Positioned.fill(child: IgnorePointer(child: ColoredBox(color: Color(0x55FF3A1F)))),
          ]),
        ),
      );
    });
  }

  Widget _bars() {
    Widget bar(String label, int v, int max, Color color, Key key, {double h = 9, String? right}) => Row(children: [
          SizedBox(
              width: 48,
              child: Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.text, fontSize: 12, fontWeight: FontWeight.w700))),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(5),
              child: LinearProgressIndicator(
                key: key,
                value: max <= 0 ? 0 : (v / max).clamp(0.0, 1.0),
                minHeight: h,
                backgroundColor: const Color(0x66000000),
                valueColor: AlwaysStoppedAnimation(color),
              ),
            ),
          ),
          SizedBox(
            width: 92,
            child: Text(right ?? '${comma(v)} / ${comma(max)}',
                textAlign: TextAlign.right,
                style: const TextStyle(color: AppColors.text, fontSize: 11.5)),
          ),
        ]);
    return Column(children: [
      bar('HP', t.hp, t.heroMaxHp, const Color(0xFFE25B5B), const Key('lampHp')),
      if (t.mpMax > 0) ...[
        const SizedBox(height: 3),
        bar('MP', t.mp, t.mpMax, const Color(0xFFA86BFF), const Key('lampMp')),
      ],
      for (var i = 0; i < t.allies.length; i++) ...[
        const SizedBox(height: 3),
        bar(t.allies[i].name, t.allies[i].hp, t.allies[i].maxHp, const Color(0xFF5FD08A), Key('lampAllyHp_$i'),
            h: 6,
            right: t.allies[i].down
                ? '쉬는 중'
                : t.allies[i].skill == null
                    ? ''
                    : t.allyReady(i)
                        ? '스킬 준비됨'
                        : '스킬까지 ${t.allies[i].wait}턴'),
      ],
    ]);
  }

  Widget _commands() {
    final hinted = _busy ? const <LampCmd>{} : t.hinted;
    Widget cell(LampCmd cmd, {required Widget icon, required String label, String? sub, bool gold = false}) {
      final can = !_busy && t.can(cmd);
      final hint = hinted.contains(cmd);
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.all(3),
          child: Opacity(
            opacity: can ? 1 : 0.4,
            child: GestureDetector(
              key: Key('lampCmd_${cmd.name}'),
              behavior: HitTestBehavior.opaque,
              onTap: can ? () => _go(cmd) : null,
              child: AnimatedContainer(
                key: hint ? Key('lampHint_${cmd.name}') : null,
                duration: const Duration(milliseconds: 300),
                height: gold ? 54 : 68,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: gold && can
                        ? const [Color(0xFF5A4512), Color(0xFF3A2C0A)]
                        : const [Color(0xFF262257), Color(0xFF201C4A)],
                  ),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                      color: hint
                          ? const Color(0xFF6BD97A)
                          : gold && can
                              ? AppColors.goldBright
                              : const Color(0xFF6A5A2A),
                      width: hint ? 2.2 : 1.4),
                  boxShadow: hint
                      ? const [BoxShadow(color: Color(0x886BD97A), blurRadius: 12)]
                      : gold && can
                          ? const [BoxShadow(color: Color(0x88E3B95A), blurRadius: 10)]
                          : null,
                ),
                child: gold
                    ? Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        SizedBox(width: 30, height: 30, child: icon),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        color: can ? AppColors.goldBright : AppColors.text,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w800)),
                                if (sub != null)
                                  Text(sub,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(color: AppColors.textMuted, fontSize: 9.5)),
                              ]),
                        ),
                      ])
                    : Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        SizedBox(width: 26, height: 26, child: icon),
                        const SizedBox(height: 2),
                        Text(label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: AppColors.text, fontSize: 12.5, fontWeight: FontWeight.w800)),
                        if (sub != null)
                          Text(sub,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: AppColors.textMuted, fontSize: 9.5)),
                      ]),
              ),
            ),
          ),
        ),
      );
    }

    Widget skillCell(LampCmd cmd) {
      final s = t.skillOf(cmd);
      if (s == null) {
        return cell(cmd,
            icon: const Icon(Icons.lock_outline_rounded, color: AppColors.textMuted),
            label: '빈칸',
            sub: c.jobsOpen ? '스킬을 끼워요' : '직업 각성 뒤');
      }
      final js = JobRules.parseSkill(s.key);
      return cell(cmd,
          icon: js == null ? const Icon(Icons.auto_awesome) : SkillArt.jobIcon(js, size: 26),
          label: s.name,
          sub: t.armor > 0 && s.attack ? '갑옷을 깨요' : 'MP ${s.mp}');
    }

    Widget allyCell(int i) {
      final cmd = i == 0 ? LampCmd.ally0 : LampCmd.ally1;
      final a = t.allies[i];
      final s = a.skill;
      return cell(cmd,
          gold: true,
          icon: i < _looks.length ? AllyFace(look: _looks[i], size: 30) : const Icon(Icons.person_rounded),
          label: '${a.name} 스킬',
          sub: a.down
              ? '쉬는 중'
              : s == null
                  ? '끼운 스킬이 없어요'
                  : t.allyReady(i)
                      ? s.name
                      : '${s.name} · ${a.wait}턴 뒤');
    }

    final p = t.bestPotion;
    return Column(children: [
      Row(children: [
        cell(LampCmd.strike,
            icon: Image.asset('assets/images/fx_slash.webp', errorBuilder: (_, __, ___) => const Icon(Icons.flash_on)),
            label: '공격',
            sub: t.armor > 0 ? '갑옷에 거의 막혀요' : '기본 공격'),
        skillCell(LampCmd.skill1),
        skillCell(LampCmd.skill2),
      ]),
      Row(children: [
        cell(LampCmd.guard,
            icon: Image.asset('assets/images/fx_guard.webp', errorBuilder: (_, __, ___) => const Icon(Icons.shield)),
            label: t.bound ? '버티기' : '방어',
            sub: t.bound ? '묶여서 못 움직여요' : '받는 피해 줄임'),
        cell(LampCmd.potion,
            icon: const GameIcon('potion', size: 26),
            label: '물약',
            sub: p == null
                ? '물약이 없어요'
                : '남은 ${math.min(t.potionsLeftThisFight, p.count - (t.potionsUsed[p.key] ?? 0))}개'),
        const Expanded(child: SizedBox()),
      ]),
      if (t.allies.isNotEmpty)
        Row(children: [
          for (var i = 0; i < t.allies.length && i < 2; i++) allyCell(i),
          if (t.allies.length == 1) const Expanded(child: SizedBox()),
        ]),
    ]);
  }
}

class _Float {
  _Float(this.id, this.text, this.at, this.color, this.big);
  final int id;
  final String text;
  final int at;
  final Color color;
  final bool big;
}

class _FloatNum extends StatelessWidget {
  const _FloatNum({super.key, required this.f, required this.left, required this.top});
  final _Float f;
  final double left;
  final double top;

  @override
  Widget build(BuildContext context) => Positioned(
        left: left,
        top: top,
        child: IgnorePointer(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 850),
            builder: (context, v, child) => Opacity(
              opacity: (1 - v).clamp(0.0, 1.0),
              child: Transform.translate(offset: Offset(0, -40 * v), child: child),
            ),
            child: Text(f.text,
                style: TextStyle(
                  color: f.color,
                  fontSize: f.big ? 28 : 22,
                  fontWeight: FontWeight.w900,
                  shadows: const [Shadow(color: Colors.black, offset: Offset(0, 2), blurRadius: 2)],
                )),
          ),
        ),
      );
}
