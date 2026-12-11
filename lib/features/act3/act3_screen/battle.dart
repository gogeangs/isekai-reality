part of '../act3_screen.dart';

/// 3막 싸움 (동료 둘과 함께). 끝나면 결과를 돌려줌
class Act3BattleScreen extends StatefulWidget {
  const Act3BattleScreen({
    super.key,
    required this.controller,
    this.placeId,
    this.encounter,
    this.tickInterval = const Duration(milliseconds: 900),
  });

  final AppController controller;

  /// 지역 지도 필드 사냥 (encounter 가 없을 때)
  final String? placeId;
  final A3Enc? encounter;
  final Duration tickInterval;

  @override
  State<Act3BattleScreen> createState() => _Act3BattleScreenState();
}

class _Act3BattleScreenState extends State<Act3BattleScreen> {
  AppController get c => widget.controller;
  Battle? _battle;

  /// 등불 보스는 턴제
  LampTurn? _lamp;
  Act3FightResult? _result;
  late final A3Enc? _enc = widget.encounter;
  late final PlaceInfo? _place = Act3Rules.place(_enc?.place ?? widget.placeId ?? '');
  late final bool _escort = _enc?.kind == A3Kind.escort;
  late final List<({String? art, String? face, int color})> _looks = [
    for (final a in _escort ? c.escortAmbushAllies : c.partyAllies) c.allyLook(a),
  ];

  late final RegionContent? _reg = RegionRules.byPlace(_enc?.place ?? '');
  int get _floorNo => _reg == null ? c.floorNow : c.regionFloorNow(_reg);

  String get _title => switch (_enc?.kind) {
        A3Kind.floor || A3Kind.mid || A3Kind.lamp => '${_reg?.dungeonName ?? '문지기 지하 요새'} $_floorNo층',
        A3Kind.den when _reg != null => _reg.hidden.name,
        A3Kind.den => '바람의 굴',
        A3Kind.nest => '하피 둥지',
        A3Kind.escort => '수레 습격',
        _ => _place == null ? '다리 너머' : placeName(c, _place),
      };

  @override
  void initState() {
    super.initState();
    c.holdNoticesWhile(true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // 마차 임무에 나간 동료는 빈 자리
      final away = _escort ? const <String>[] : [for (final a in c.partyAllies) if (c.cartAllies.contains(a.id)) a.name];
      if (away.isNotEmpty && mounted) {
        showTopNotice(context, '${away.join(' · ')} 마차 임무 중이에요 · 빈 자리로 싸워요',
            icon: Icons.airport_shuttle_rounded);
      }
      _start();
    });
  }

  @override
  void dispose() {
    c.holdNoticesWhile(false);
    super.dispose();
  }

  Future<void> _start() async {
    if (c.resting) {
      final ok = await confirmStopResting(context);
      if (!ok || !mounted) {
        if (mounted) Navigator.of(context).pop();
        return;
      }
    }
    final e = _enc;
    if (e != null && c.isLampTurn(e)) {
      final t = c.startLampTurn(e);
      if (!mounted) return;
      if (t == null) {
        Navigator.of(context).pop();
        return;
      }
      setState(() => _lamp = t);
      return;
    }
    final b = e != null ? c.startEncounter(e) : c.startAct3Fight(widget.placeId ?? '');
    if (!mounted) return;
    if (b == null) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _battle = b);
  }

  Future<void> _finish() async {
    final l = _lamp;
    final r = l != null ? await c.finishLampTurn(l) : await c.finishAct3Fight(_battle!);
    if (!mounted) return;
    setState(() => _result = r);
    // 동료 장비가 망가졌으면 위 알림
    for (final line in c.takeAllyBroken()) {
      showTopNoticeQueued(context, line, icon: Icons.build_rounded);
    }
    // 길의 단서 셋이 다 모이면 큰 알림
    if (c.takeRoadFound() case final n?) await showRoadFound(context, n);
  }

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    final b = _battle;
    final inFort = switch (_enc?.kind) {
      A3Kind.floor || A3Kind.mid || A3Kind.lamp => true,
      _ => false,
    };
    return Scaffold(
      key: const Key('act3Battle'),
      backgroundColor: AppColors.deepNight,
      bottomNavigationBar: _result == null
          ? null
          : SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: FrameButton(
                  key: const Key('act3Back'),
                  label: _escort
                      ? '게시판으로'
                      : _result!.won ? (inFort ? '계속' : '지도로') : (_reg == null ? '피난민 야영지로' : '${_reg.townName}(으)로'),
                  onPressed: () => Navigator.of(context).pop(_result),
                ),
              ),
            ),
      body: NightBackground(
        child: Padding(
          padding: EdgeInsets.fromLTRB(14, pad.top + 6, 14, pad.bottom + 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              OrnateTopBar(title: _title, onBack: null),
              const SizedBox(height: 10),
              Expanded(
                child: _result != null
                    ? _resultView(_result!)
                    : _lamp != null
                        ? LampTurnView(
                            key: const Key('lampTurn'),
                            controller: c,
                            turn: _lamp!,
                            background: _enc?.background,
                            fast: c.fastBattle,
                            onFinished: _finish,
                          )
                        : b == null
                            ? const SizedBox()
                            : BattleView(
                                battle: b,
                                fit: true,
                                allyArts: _looks,
                                jobSkills: c.battleBarJobSlots,
                                bar: c.battleBar,
                                emptySlots: c.skillPageOpen,
                                jobMp: () => c.jobMp,
                                onJobSkill: c.payBattleSkill,
                                onMasterySkill: c.payMasterySkill,
                                background: _enc?.background ?? _place?.background ?? Act3Rules.fallbackBackground,
                                aura: switch (c.gear.sets.look) {
                                  final set? => Color(BossGearRules.info(set).aura),
                                  null => null,
                                },
                                onFinished: _finish,
                                // 위 띠 (요새 층 · 보스)
                                floorLabelOf: (b) => switch (_enc?.kind) {
                                  A3Kind.mid || A3Kind.lamp || A3Kind.den => 'BOSS',
                                  A3Kind.floor => '$_floorNo층',
                                  _ => b.floors.length == 1 ? '필드 전투' : '${b.floor + 1} / ${b.floors.length}마리',
                                },
                                tickInterval: widget.tickInterval,
                                playerName: c.profile.name,
                                look: c.profile.look,
                                heroJob: c.heroJobArt,
                                vibrate: c.vibrate,
                                sound: c.sound,
                                hour: c.now.hour,
                                season: SeasonRules.of(c.now),
                                weapon: weaponKindOf(c.armory.wornIn(EquipSlot.weapon)?.base),
                                fast: c.fastBattle,
                                onFastChanged: c.setFastBattle,
                                onAutoChanged: (hp, cure) => c.setAutoUse(hpPercent: hp, cure: cure),
                                poisonTip: !c.poisonTipSeen,
                                onPoisonTipShown: c.markPoisonTipSeen,
                                // 3막 실시간 싸움 타격감
                                tapFeel: true,
                                shake: c.screenShake,
                              ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _resultView(Act3FightResult r) {
    final foe = _battle?.floors.first.monster ?? _enc!.foes.first;
    return ListView(children: [
      BulssiLine(
          line: r.won
              ? (r.firstFight ? '저쪽 세계에서의 첫 싸움, 해냈어! 리안이랑 가렌도 같이였어.' : Monsters.info(foe).huntLine)
              : _escort
                  ? '이번엔 물러났어. 수레는 지켰으니 호위 보상은 그대로야.'
                  : '이번엔 물러났어. 야영지에서 숨 좀 돌리자. 얻은 건 그대로야.',
          mood: r.won ? SpiritMood.cheer : SpiritMood.worried),
      const SizedBox(height: 10),
      if (r.won)
        OrnatePanel(
          key: const Key('act3Reward'),
          ornament: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('경험치 +${r.exp} · 금화 +${r.gold}', textAlign: TextAlign.center, style: AppText.name(size: 16)),
              if (r.tickets > 0)
                Text('모집권 +${r.tickets}',
                    textAlign: TextAlign.center, style: const TextStyle(color: AppColors.goldBright, fontSize: 14)),
              for (final it in r.items) ...[
                const SizedBox(height: 8),
                Row(children: [
                  EquipIcon(base: it.base, grade: it.grade, size: 52),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [EquipName(it, size: 15), ItemStats(it, fontSize: 12)],
                    ),
                  ),
                ]),
              ],
              for (final e in r.allyLevels.entries) ...[
                const SizedBox(height: 6),
                Text('${e.key} Lv.${e.value}!',
                    textAlign: TextAlign.center, style: const TextStyle(color: AppColors.goldBright, fontSize: 14)),
              ],
              for (final l in r.lines) ...[
                const SizedBox(height: 8),
                KText(l,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.text, fontSize: 13.5, height: 1.4)),
              ],
              if (r.firstFight) ...[
                const SizedBox(height: 8),
                const Text('일지 · 「잿빛 들판에서 첫 싸움」을 끝냈어요',
                    textAlign: TextAlign.center, style: TextStyle(color: AppColors.text, fontSize: 13)),
              ],
              // 가방이 가득해 남은 것 (보통 싸움만)
              BattleRestBlock(controller: c),
              // 이 싸움으로 채운 길
              if (r.road > 0) ...[
                const SizedBox(height: 6),
                Text('길 +${comma(r.road)}보',
                    key: const Key('act3RoadGain'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
              ],
            ],
          ),
        ),
    ]);
  }
}

/// 여정 기력 안내 한 줄 (점 · 글 · 오른쪽 작은 표)
class EnergyInfoLine extends StatelessWidget {
  const EnergyInfoLine({super.key, required this.text, this.tag, this.tagOn = false});

  final String text;
  final String? tag;
  final bool tagOn;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Padding(
            padding: EdgeInsets.only(top: 7, right: 8),
            child: Icon(Icons.circle, size: 6, color: AppColors.goldBright),
          ),
          Expanded(
            child: KText(text, style: const TextStyle(color: AppColors.text, fontSize: 14, height: 1.4)),
          ),
          if (tag != null) ...[
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: tagOn ? const Color(0x3348C774) : const Color(0x22FFFFFF),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(tag!,
                  style: TextStyle(
                      color: tagOn ? const Color(0xFF7BE0A0) : AppColors.textMuted,
                      fontSize: 12,
                      fontWeight: FontWeight.w700)),
            ),
          ],
        ]),
      );
}
