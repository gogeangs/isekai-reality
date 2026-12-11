import 'dart:math' as math;

import 'dart:async';

import 'package:flutter/gestures.dart' show Drag;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';

import '../../app_controller.dart';
import '../../core/rules/rules.dart'
    show BoardRules, EquipSlot, EquipmentRules, HarvestTool, GardenRules, MaterialId, TavernRules, TrainingRules, JobRules, JobSkill, JobId;
import '../jobs/skill_icon.dart' show SkillArt, JobEmblem;
import '../jobs/guild_screen.dart' show GuildScreen;
import '../../theme/app_colors.dart';
import '../bulssi/bulssi_bubble.dart';
import '../status/stat_screen.dart' show statDraftLeft;
import 'spotlight.dart';
import 'targets.dart';

part 'feature_tour/bridge.dart';
part 'feature_tour/views.dart';

/// Lv.3~6 기능 안내 (-2).
///
/// Lv.1~2 튜토리얼처럼 단계마다 누를 곳 하나만 밝게 + 손가락, 말풍선 하나,
/// 「건너뛰기」는 언제든. 밝힌 곳은 실제 버튼을 그대로 누르게 비워 둔다.
///
/// 단계는 저장하지 않고 지금 상태(무기를 가졌는지, 입었는지 …)로 매번 정한다.
/// 그래서 이미 해 본 단계는 저절로 건너뛰고, 앱을 껐다 켜도 이어서 한다.
/// 끝나거나 건너뛰면 그 기능 안내는 다시 나오지 않는다 ([AppController.markFeatureIntro]).

class FeatureTourLayer extends StatefulWidget {
  const FeatureTourLayer({super.key, required this.controller});

  final AppController controller;

  static const tStatus = 0, tBag = 1, tMap = 2, tVillage = 3;

  @override
  State<FeatureTourLayer> createState() => _FeatureTourLayerState();
}

class _FeatureTourLayerState extends State<FeatureTourLayer> {
  AppController get c => widget.controller;
  TourBridge get b => tourBridge;

  Timer? _retry;
  int _tries = 0;
  String _lastSig = '';

  /// 한 번만 하는 자동 이동 (예: 무기를 입으면 상태 화면으로)
  final Set<String> _once = {};

  /// 안내를 시작할 때 이미 해 본 기능인지 (그러면 바로 끝)
  final Map<Feature, bool> _startedDone = {};

  @override
  void initState() {
    super.initState();
    b.addListener(_changed);
    tutorialMonsterRect.addListener(_changed);
    firstPotionMadeTick.addListener(_potionDone);
    // 화면이 바뀐 뒤(카드를 고르는 등)마다 다시 본다. 바뀐 게 없으면 다시 그리지 않는다
    SchedulerBinding.instance.addPersistentFrameCallback((_) {
      if (!_alive || _queued) return;
      if (_shownFeature == null &&
          c.pendingFeatureIntro == null &&
          !c.skillIntroPending &&
          !c.shelterIntroPending &&
          !c.trainingIntroPending &&
          !c.gardenIntroPending &&
          !c.tavernIntroPending &&
          !_skillMode) {
        return;
      }
      _queued = true;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        _queued = false;
        if (_alive && mounted) _compute();
      });
    });
  }

  bool _alive = true;

  @override
  void dispose() {
    _alive = false;
    b.removeListener(_changed);
    tutorialMonsterRect.removeListener(_changed);
    firstPotionMadeTick.removeListener(_potionDone);
    _retry?.cancel();
    _waitTimer?.cancel();
    super.dispose();
  }

  void _changed() {
    if (mounted) _queue();
  }

  void _potionDone() {
    _potionMade = true;
    if (mounted) _queue();
  }

  void _openTab(int t) => b.openTab?.call(t);

  /// 그리는 중에는 상태를 바꾸지 않는다: 다음 화면에서
  void _guide({bool? hunt, bool? harvest, EquipSlot? glow, bool clearGlow = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (hunt != null) c.guideHunt = hunt;
      if (harvest != null) c.guideHarvest = harvest;
      if (glow != null) tourGlowSlot.value = glow;
      if (clearGlow) tourGlowSlot.value = null;
    });
  }

  void _goHome(int t) {
    b.popToRoot();
    _openTab(t);
  }

  void _doOnce(String id, VoidCallback f) {
    if (_once.contains(id)) return;
    _once.add(id);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) f();
    });
  }

  Future<void> _finish(Feature f) async {
    tourGlowSlot.value = null;
    c.guideHunt = false;
    c.guideHarvest = false;
    c.guideSpotId = null;
    firstPotionPicked.value = false;
    _once.clear();
    await c.markFeatureIntro(f);
  }

  /// 홈 칸 [t] 에 있는 [key] 를 비추고, 다른 칸이면 아래 메뉴 칸부터
  TourStep _homeTarget(int t, Key key, String navLine, String line,
      {bool round = false}) {
    if (b.top != 'home') {
      return TourStep(navLine, button: ('가 보기', () => _goHome(t)));
    }
    if (b.tab != t) {
      return TourStep(navLine,
          hole: rectOf(tutorialNavKeys[t])?.inflate(4),
          wait: rectOf(tutorialNavKeys[t]) == null);
    }
    final r = rectOfKey(key);
    return TourStep(line,
        hole: r?.inflate(4), round: round, scrollTo: key, wait: r == null);
  }

  /// 마을의 시설 [facility] 로 들어가기
  /// 대장간 첫 화면 · 기능 화면 어디든
  bool get _inSmithy => b.top != null && b.top!.startsWith('smithy');

  TourStep _toFacility(String screen, String key, String navLine, String line) {
    if (b.top == screen) return const TourStep('');
    return _homeTarget(FeatureTourLayer.tVillage, Key(key), navLine, line);
  }

  /// 맨 위 화면의 [key] 를 비춘다
  TourStep _here(Key key, String line, {String label = '눌러 보세요'}) {
    final r = rectOfKey(key);
    return TourStep(line,
        hole: r?.inflate(4), scrollTo: key, wait: r == null, label: label);
  }

  TourStep? _step(Feature f) {
    switch (f) {
      case Feature.stats:
        return _stats(f);
      case Feature.smithy:
        return _smithy(f);
      case Feature.board:
        return _board(f);
      case Feature.harvest:
        return _harvest(f);
      case Feature.alchemy:
        return _alchemy(f);
      case Feature.ore:
        return _openSpot(f, const [HarvestTool.pickaxe]);
      case Feature.wood:
        return _openSpot(f, const [HarvestTool.axe, HarvestTool.rod]);
      case Feature.relic:
        return _openSpot(f, const [HarvestTool.brush]);
    }
  }

  // ───────────── Lv.8~10 새 채집 자리 (가볍게)
  // 「새로 열렸어요」 카드 + 정령 한마디. 가까이에 새 채집 자리 하나가 생긴다.
  // 그 도구가 없으면 마을 → 대장간 칸만 가리키고 끝 (도구 만들기는 스스로)

  TourStep? _openSpot(Feature f, List<HarvestTool> tools) {
    final line = _openedLines[f]!;
    if (!c.featureAnnounced(f)) {
      // 카드를 띄우려면 단계가 있어야 한다 (카드가 정령 한마디를 함께 보여 준다)
      return TourStep(line, button: ('알겠어', () => _finish(f)));
    }
    final missing = tools.any((t) => c.toolDurability(t) <= 0);
    if (!missing || _inSmithy) {
      _doOnce('end', () => _finish(f));
      return null;
    }
    if (b.topIsPopup || b.top == null) return null;
    return _toFacility('smithy', 'facility_smithy',
        '도구가 있어야 캘 수 있어. 대장간에 가 보자!', '대장간을 눌러 봐!');
  }

  static const Map<Feature, String> _openedLines = {
    Feature.alchemy: '약초 덤불을 찾았어! 약초로 물약도 만들 수 있대. 연금술 공방에 가 보자!',
    Feature.ore: '저 바위, 반짝이는 게 보여? 곡괭이가 있으면 광석을 캘 수 있어!',
    Feature.wood: '쓰러진 나무랑 물가도 보이기 시작했어. 도끼랑 낚싯대를 챙겨 볼까?',
    Feature.relic: '땅속에서 오래된 빛이 느껴져… 고대 유물이야. 붓으로 조심조심 털어 보자.',
  };

  /// 첫 물약을 만들고 「완성」 한마디를 보여 주는 중
  bool _potionMade = false;

  /// 재료가 모자라 지도를 가리킨 뒤 기다리는 재료 ('herb' 약초 · 'jelly' 젤리).
  /// 그 재료가 모이면 다음 안내로 이어진다
  String? _waitFor;

  /// 첫 물약 뒤 두 번째 한마디 (가마솥 시간)
  bool _potionMore = false;

  // ───────────── Lv.7 약초 덤불 + 연금술 공방 → 첫 물약
  TourStep? _alchemy(Feature f) {
    final line = _openedLines[f]!;
    if (!c.featureAnnounced(f)) {
      return TourStep(line, button: ('알겠어', () => _finish(f)));
    }
    _startedDone.putIfAbsent(f, () => c.alchemy.discovered.isNotEmpty);
    if (_startedDone[f]!) {
      _doOnce('end', () => _finish(f));
      return null;
    }
    if (_potionMade) {
      if (b.topIsPopup) return null;
      if (_potionMore) {
        return TourStep('다음부터는 가마솥에서 끓는 시간이 걸려. 기다리는 동안 다녀와도 돼!',
            button: ('알겠어', () {
              _potionMade = false;
              _potionMore = false;
              _finish(f);
            }));
      }
      return TourStep('첫 물약 완성! 위험할 때 전투에서 저절로 써 줄게.',
          button: ('다음', () {
            _potionMore = true;
            _queue();
          }));
    }
    // 약초를 캘 낫이 없으면 대장간만 가리키고 끝
    if (c.toolDurability(HarvestTool.sickle) <= 0) {
      if (_inSmithy) {
        _doOnce('end', () => _finish(f));
        return null;
      }
      if (b.topIsPopup || b.top == null) return null;
      return _toFacility('smithy', 'facility_smithy',
          '약초를 캐려면 낫이 있어야 해. 대장간에 가 보자!', '대장간을 눌러 봐!');
    }
    final missing = c.firstPotionMissing;
    if (missing.isNotEmpty) {
      // 약초·젤리 둘 다 모자라면 약초 먼저
      final herb = missing.containsKey(MaterialId.herb);
      final want = herb ? 'herb' : 'jelly';
      if (_waitFor == want) return null; // 재료가 생기면 이어서
      _waitFor = null;
      if (b.topIsPopup || b.top == null) return null;
      if (b.top != 'home' || b.tab != FeatureTourLayer.tMap) {
        _doOnce('toMap:$want', () => _goHome(FeatureTourLayer.tMap));
        return const TourStep('', wait: true);
      }
      _doOnce('spot:$want', () {
        c.guideSpotId = herb ? 'guide-herb' : c.nearestSlimeId();
      });
      final r = tutorialMonsterRect.value;
      return TourStep(
          herb ? '약초 덤불에서 약초를 모아 오자!' : '슬라임 젤리가 하나 필요해. 슬라임을 잡아 보자!',
          hole: r,
          round: true,
          button: ('알겠어', () {
            _waitFor = want;
            c.guideSpotId = null;
            _queue();
          }));
    }
    _waitFor = null;
    if (c.guideSpotId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) c.guideSpotId = null;
      });
    }
    if (b.top != 'alchemy') {
      if (b.topIsPopup || b.top == null) return null;
      return _toFacility('alchemy', 'facility_alchemy',
          '재료가 모였어! 연금술 공방에 가 보자.', '연금술 공방을 눌러 봐!');
    }
    if (b.topIsPopup) return null;
    if (firstPotionPicked.value) {
      return _here(const Key('firstPotionMake'), '좋아! 이제 만들어 보자.');
    }
    return _here(const Key('firstPotionPick'), '회복 물약을 골라 봐!',
        label: '골라 보세요');
  }

  // ───────────── Lv.2 능력치 나누기: 상태 탭 → 스탯 → + → 확정

  TourStep? _stats(Feature f) {
    if (c.unspentPoints <= 0) {
      _doOnce('end', () => _finish(f));
      return null;
    }
    if (b.top == 'stats') {
      if (b.topIsPopup) return null;
      final left = statDraftLeft.value;
      if (left != null && left <= 0) {
        return _here(const Key('statConfirm'), '다 나눴으면 확정을 눌러 줘!');
      }
      final r = rectOfKey(const Key('statPanel'));
      return TourStep('원하는 능력에 나눠 줘. 되돌리기도 할 수 있어.',
          hole: r?.inflate(4), wait: r == null, label: '나눠 보세요');
    }
    if (b.top == null || b.topIsPopup) return null;
    return _homeTarget(FeatureTourLayer.tStatus, const Key('statsOpen'),
        '레벨이 올라서 힘이 생겼어! 상태에서 나눠 보자.', '여기 스탯을 눌러 봐!');
  }

  // ───────────── Lv.3 대장간: 첫 무기 고르기 → 만들기 → 입기 → 상태 무기 칸

  TourStep? _smithy(Feature f) {
    final items = c.armory.items
        .where((i) => EquipmentRules.info(i.base).slot == EquipSlot.weapon);
    final worn = c.armory.wornIn(EquipSlot.weapon);
    _startedDone.putIfAbsent(f, () => worn != null);
    if (_startedDone[f]!) {
      _doOnce('end', () => _finish(f));
      return null;
    }
    if (items.isEmpty) {
      if (!c.firstWeaponFree) {
        _doOnce('end', () => _finish(f));
        return null;
      }
      if (!_inSmithy) {
        return _toFacility('smithy', 'facility_smithy',
            '대장간이 열렸어! 마을로 가 보자.', '대장간을 눌러 봐!');
      }
      // #593 대장간 첫 화면 → 「제작」 칸 → 제작 화면
      if (b.top == 'smithy') {
        if (b.topIsPopup) return null;
        return _here(const Key('smithyCell_craft'), '첫 무기는 도르군이 그냥 만들어 준대! 제작을 눌러 봐.');
      }
      if (b.top != 'smithyCraft') return null;
      if (rectOfKey(const Key('firstWeaponCraft')) != null) {
        return _here(const Key('firstWeaponCraft'),
            '좋아! 첫 무기는 내가 낼게. 만들어 보자!');
      }
      return _here(const Key('firstWeaponPicker'),
          '마음에 드는 무기를 하나 골라 봐! 고르면 휘두르는 모습을 볼 수 있어.',
          label: '골라 보세요');
    }
    if (worn == null) {
      if (rectOfKey(const Key('equipNow')) != null) {
        return _here(const Key('equipNow'), '멋지다! 바로 입어 보자.');
      }
      final pick = items.first;
      if (rectOfKey(Key('pick_${pick.uid}')) != null) {
        return _here(Key('pick_${pick.uid}'), '방금 만든 무기를 골라 입자!');
      }
      return _homeTarget(FeatureTourLayer.tStatus, const Key('gearSlot_weapon'),
          '상태 화면에서 무기를 입어 보자!', '무기 칸을 눌러 봐!');
    }
    // 다 입었다: 상태 화면 무기 칸이 빛난다
    if (b.top != 'home' || b.tab != FeatureTourLayer.tStatus) {
      if (b.topIsPopup || b.top == null) return null;
      _doOnce('toStatus', () => _goHome(FeatureTourLayer.tStatus));
    }
    if (tourGlowSlot.value != EquipSlot.weapon) _guide(glow: EquipSlot.weapon);
    final r = rectOfKey(const Key('gearSlot_weapon'));
    return TourStep('무기 칸이 빛나지? 이제 전투에서 이 무기로 싸워!',
        hole: r?.inflate(6),
        wait: r == null,
        label: '확인',
        onTap: () => _finish(f));
  }

  // ───────────── Lv.4 게시판: 쉬운 의뢰 받기 → 지도에서 깨기 → 빨간 점 → 보상

  TourStep? _board(Feature f) {
    final bd = c.board;
    _startedDone.putIfAbsent(f, () => bd.doneToday > 0);
    if (_startedDone[f]! || bd.doneToday > 0) {
      _doOnce('end', () => _finish(f));
      return null;
    }
    int? accepted;
    for (var i = 0; i < bd.slots.length; i++) {
      if (bd.slots[i].accepted) accepted = i;
    }
    if (accepted == null) {
      _guide(hunt: false);
      // 쪽지 → 상세 창 → 수락하기
      if (b.top == 'errandDetail') {
        final slot = bd.slots.indexWhere((s) => s.templateId != null);
        return _here(Key('errandAccept_${slot < 0 ? 0 : slot}'), '수락하기를 눌러 봐!');
      }
      if (b.top != 'board') {
        return _toFacility('board', 'facility_board',
            '의뢰 게시판이 열렸어! 마을로 가 보자.', '의뢰 게시판을 눌러 봐!');
      }
      _doOnce('errand', c.prepareGuideErrand);
      var slot = bd.slots
          .indexWhere((s) => s.templateId == BoardRules.guideErrand.id);
      if (slot < 0) slot = bd.slots.indexWhere((s) => s.templateId != null);
      if (slot < 0) {
        _doOnce('end', () => _finish(f));
        return null;
      }
      return _here(Key('errandNote_$slot'), '쉬운 의뢰부터 받아 보자! 쪽지를 눌러 봐.');
    }
    if (c.questRewardsReady == 0) {
      // 지도에서 깨기
      if (b.topIsPopup || (b.top != 'home' && b.top != 'board')) return null;
      _guide(hunt: true);
      if (b.top != 'home' || b.tab != FeatureTourLayer.tMap) {
        _doOnce('toMap', () => _goHome(FeatureTourLayer.tMap));
        return const TourStep('', wait: true);
      }
      // 만남 카드가 뜨면 카드의 「사냥하기」를 가리킨다
      final hunt = rectOfKey(const Key('monsterCardHunt'));
      if (hunt != null) {
        return TourStep('바로 여기야! 사냥하기를 눌러 봐.',
            hole: hunt.inflate(4), label: '사냥하기');
      }
      final r = tutorialMonsterRect.value;
      return TourStep(
          r == null
              ? '지도에서 몬스터 하나만 잡아 보자! 의뢰가 저절로 세어져.'
              : '바로 옆에 몬스터가 있어! 하나만 잡아 보자.',
          hole: r,
          round: true);
    }
    _guide(hunt: false);
    if (b.top == 'errandDetail') {
      return _here(Key('errandClaim_$accepted'), '보상을 받자!');
    }
    if (b.top != 'board') {
      if (b.top == 'home' && b.tab != FeatureTourLayer.tVillage) {
        final nav = rectOf(tutorialNavKeys[FeatureTourLayer.tVillage]);
        return TourStep('의뢰를 다 했어! 마을에 빨간 점이 생겼지? 눌러 봐.',
            hole: nav?.inflate(4), wait: nav == null);
      }
      return _toFacility('board', 'facility_board',
          '의뢰를 다 했어! 마을로 가 보자.', '의뢰 게시판에서 보상을 받자!');
    }
    return _here(Key('errandNote_$accepted'), '쪽지가 빛나! 눌러서 보상을 받자.');
  }

  // ───────────── Lv.5 채집: 첫 도구 만들기 → 가까운 꽃 → 미니게임 → 얻은 것

  TourStep? _harvest(Feature f) {
    _startedDone.putIfAbsent(f, () => c.harvestTotal > 0);
    if (_startedDone[f]!) {
      _doOnce('end', () => _finish(f));
      return null;
    }
    if (!c.harvestToolsReady) {
      if (!_inSmithy) {
        return _toFacility('smithy', 'facility_smithy',
            '이제 꽃이랑 버섯을 딸 수 있어! 먼저 대장간에서 도구를 만들자.',
            '대장간을 눌러 봐!');
      }
      // #593 대장간 첫 화면 → 「제작」 칸 → 제작 화면의 첫 채집 도구
      if (b.top == 'smithy') {
        if (b.topIsPopup) return null;
        return _here(const Key('smithyCell_craft'), '채집 도구는 제작에 있어. 눌러 봐!');
      }
      if (b.top != 'smithyCraft') return null;
      return _here(const Key('firstToolMake'), '채집 도구도 내가 낼게. 만들어 보자!');
    }
    if (c.harvestTotal == 0) {
      if (b.top == null) return null; // 미니게임 중
      if (b.topIsPopup) {
        if (rectOfKey(const Key('harvestGame')) != null) {
          return _here(const Key('harvestGame'), '미니게임으로 따면 더 많이 얻을 수 있어!');
        }
        return null;
      }
      if (!c.hasLocation) {
        return TourStep('위치를 켜면 가까운 꽃밭이랑 버섯이 지도에 보여. 걸으면서 찾아 봐!',
            button: ('알겠어', () => _finish(f)));
      }
      _guide(harvest: true);
      if (b.top != 'home' || b.tab != FeatureTourLayer.tMap) {
        _doOnce('toMap', () => _goHome(FeatureTourLayer.tMap));
        return const TourStep('', wait: true);
      }
      final r = tutorialMonsterRect.value;
      return TourStep('바로 옆에 꽃이 피었어! 눌러 봐.', hole: r, round: true);
    }
    // 얻은 것 확인: 가방
    if (b.topIsPopup || b.top == null) return null;
    if (b.top != 'home' || b.tab != FeatureTourLayer.tBag) {
      if (b.top != 'home') {
        return TourStep('딴 것은 가방에 들어갔어! 확인해 보자.',
            button: ('가방 보기', () => _goHome(FeatureTourLayer.tBag)));
      }
      final nav = rectOf(tutorialNavKeys[FeatureTourLayer.tBag]);
      return TourStep('딴 것은 가방에 들어갔어! 확인해 보자.',
          hole: nav?.inflate(4), wait: nav == null);
    }
    return TourStep('여기 들어왔어! 꽃이랑 버섯은 물약을 만들 때 써.',
        button: ('알겠어', () => _finish(f)));
  }

  // 가리키는 곳이 화면 안에 다 들어올 때까지 굴린다.
  // 굴린 뒤 자리를 다시 재고, 아직 덜 보이면 몇 번 더 (손으로 굴리는 것과 싸우지 않게
  // 한 단계에 6번까지, 0.4초 간격)
  String _scrollSig = '';
  int _scrollTries = 0;
  DateTime? _scrollAt;

  void _scrollIntoView(Feature f, TourStep? step) {
    final key = step?.scrollTo;
    final h = step?.hole;
    if (step == null || key == null || h == null) return;
    final size = MediaQuery.sizeOf(context);
    final pad = MediaQuery.paddingOf(context);
    var top = pad.top + 56; // 위쪽 제목·건너뛰기 줄
    var bottom = size.height - pad.bottom - 12;
    // 굴러가는 칸이 화면 일부만 쓰면(대장간처럼 위쪽이 붙어 있으면) 그 칸 안에 다 보여야 함
    final target = elementOfKey(key);
    if (target != null && target.mounted) {
      final vp = Scrollable.maybeOf(target)?.context.findRenderObject();
      if (vp is RenderBox && vp.attached && vp.hasSize) {
        final o = vp.localToGlobal(Offset.zero);
        if (o.dy > top) top = o.dy;
        if (o.dy + vp.size.height < bottom) bottom = o.dy + vp.size.height;
      }
    }
    // 다 보이면 끝. 화면보다 큰 칸은 굴려도 다 들어오지 않으니 그대로
    if (h.top >= top && h.bottom <= bottom) return;
    if (h.height > bottom - top) return;
    final sig = '${f.name}:${step.line}';
    if (sig != _scrollSig) {
      _scrollSig = sig;
      _scrollTries = 0;
      _scrollAt = null;
    }
    final now = DateTime.now();
    if (_scrollTries >= 6 ||
        (_scrollAt != null &&
            now.difference(_scrollAt!) < const Duration(milliseconds: 400))) {
      return;
    }
    final e = elementOfKey(key);
    if (e == null || !e.mounted) return;
    _scrollTries++;
    _scrollAt = now;
    Scrollable.ensureVisible(e,
        alignment: 0.45, duration: const Duration(milliseconds: 250));
    _scheduleRetry('$sig:scroll$_scrollTries');
  }

  void _scheduleRetry(String sig) {
    if (sig != _lastSig) {
      _lastSig = sig;
      _tries = 0;
    }
    if (_tries >= 16) return;
    _tries++;
    _retry?.cancel();
    _retry = Timer(const Duration(milliseconds: 350), () {
      if (mounted) _queue();
    });
  }

  // 단계는 그린 뒤에 정한다 (그리는 중에는 화면 위 자리를 찾을 수 없다)
  TourStep? _shown;
  Feature? _shownFeature;
  bool _queued = false;

  void _queue() {
    if (_queued) return;
    _queued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _queued = false;
      if (mounted) _compute();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  static bool _same(TourStep? a, TourStep? b) {
    if (a == null || b == null) return a == b;
    return a.line == b.line &&
        a.hole == b.hole &&
        a.round == b.round &&
        a.label == b.label &&
        a.button?.$1 == b.button?.$1 &&
        a.opened == b.opened &&
        (a.onTap == null) == (b.onTap == null);
  }

  // ───────────── 스킬 페이지가 열렸을 때: 카드 → 상태 → 스킬 → 전투 칸

  /// 스킬 안내를 그리는 중인지
  bool _skillMode = false;

  /// 「새로 열렸어요」 카드를 넘겼는지 (앱을 끄면 다시 카드부터)
  bool _skillCardSeen = false;

  Future<void> _finishShelter() async {
    await c.markShelterIntro();
    _queue();
  }

  Future<void> _finishTraining() async {
    await c.markTrainingIntro();
    _queue();
  }

  Future<void> _finishGarden() async {
    await c.markGardenIntro();
    _queue();
  }

  Future<void> _finishTavern() async {
    await c.markTavernIntro();
    _queue();
  }

  /// Lv.20 보조 직업 카드 → 「가 보기」 조합 (빈 보조 칸이 세 번 빛남)
  Future<void> _finishSubJob({bool go = false}) async {
    await c.markSubJobIntro();
    if (go) {
      tourBridge.navKey.currentState?.push(MaterialPageRoute<void>(
          builder: (_) => GuildScreen(controller: c, glowSub: true)));
    }
    _queue();
  }

  Future<void> _finishSkill() async {
    _skillCardSeen = false;
    await c.markSkillIntro();
    _queue();
  }

  TourStep? _skillIntro() {
    if (!_skillCardSeen) {
      // 내 주 직업 ① 스킬 그림 (직업이 없으면 icon_medal)
      final mj = c.mainJob;
      return TourStep('스킬 페이지가 열렸어! 전투에서 쓸 스킬을 고를 수 있어.',
          opened: ('스킬', mj == null ? 'icon_medal' : 'job_skill:${JobRules.firstOf(mj).name}'),
          button: ('가 보기', () {
        _skillCardSeen = true;
        _queue();
      }));
    }
    if (b.top == 'skills') {
      if (b.topIsPopup) return null;
      final r = rectOfKey(const Key('skillSlot_0'));
      return TourStep('첫 스킬은 벌써 끼워 뒀어! 전투에서 눌러 써 봐.',
          hole: r?.inflate(4),
          wait: r == null,
          button: ('알겠어요', _finishSkill));
    }
    if (b.top == null || b.topIsPopup) return null;
    return _homeTarget(FeatureTourLayer.tStatus, const Key('skillsOpen'),
        '상태에서 스킬을 볼 수 있어!', '여기 스킬을 눌러 봐!');
  }

  TourStep _openedStep(Feature f) {
    final (name, icon, line) = switch (f) {
      Feature.stats => ('스탯', 'icon_medal', ''),
      Feature.smithy => ('대장간', 'icon_smithy', '대장간이 열렸어! 첫 무기는 내가 낼게.'),
      Feature.board => ('의뢰 게시판', 'icon_board', '의뢰 게시판이 열렸어! 쉬운 의뢰부터 해 보자.'),
      Feature.harvest => ('채집', 'map_harvest_flower', '이제 꽃이랑 버섯을 딸 수 있어!'),
      Feature.alchemy => ('약초 덤불 · 연금술 공방', 'icon_alchemy', _openedLines[f]!),
      Feature.ore => ('광석 바위 · 보석 광맥', 'card_open_ore', _openedLines[f]!),
      Feature.wood => ('쓰러진 나무 · 물가', 'card_open_wood', _openedLines[f]!),
      Feature.relic => ('고대 유물', 'map_harvest_relic', _openedLines[f]!),
    };
    return TourStep(line, opened: (name, icon), button: ('가 보기', () {
      // 한 번만 (껐다 켜면 남은 안내 단계부터)
      c.markFeatureAnnounced(f).then((_) => _queue());
    }));
  }

  /// 누를 곳을 기다리기 시작하면 3초 타이머 (끝내 못 찾으면 안내 끝 = 봤음)
  String? _waitSig;
  Timer? _waitTimer;
  bool _waitExpired = false;

  /// 이미 그만둔 기다림 (한 번만 끝내기 · 매 프레임 다시 부르지 않게)
  final Set<String> _gaveUp = {};
  static const Duration _waitLimit = Duration(seconds: 3);

  bool _waitedTooLong(String sig) {
    if (_waitSig != sig) {
      _waitSig = sig;
      _waitExpired = false;
      _waitTimer?.cancel();
      _waitTimer = Timer(_waitLimit, () {
        _waitExpired = true;
        if (mounted) _queue();
      });
      return false;
    }
    return _waitExpired;
  }

  void _compute() {
    final f = c.pendingFeatureIntro;
    TourStep? step;
    var skill = false;
    String? kind;
    if (f == null &&
        c.skillIntroPending &&
        !b.paused &&
        !c.holdNotices &&
        c.ready) {
      skill = true;
      kind = 'skill';
      step = _skillIntro();
      if (step != null && step.wait) {
        if (_waitedTooLong('skills:${step.line}')) {
          if (_gaveUp.add('skills:${step.line}')) unawaited(_finishSkill());
          step = null;
        } else {
          _scheduleRetry('skills:${step.line}');
        }
      }
    } else if (f == null &&
        c.shelterIntroPending &&
        !b.paused &&
        !c.holdNotices &&
        c.ready &&
        (b.top == null || b.top == 'home')) {
      // 펫 쉼터 「새로 열렸어요」 카드 (한 번만, 예전 Lv.11 이상 계정도)
      skill = true;
      kind = 'shelter';
      step = TourStep('펫 쉼터가 열렸어! 알은 둥지에서, 지친 펫은 여기서 쉬어.',
          opened: ('펫 쉼터', 'village_shelter'),
          button: ('알겠어', _finishShelter));
    } else if (f == null &&
        c.subJobIntroPending &&
        !b.paused &&
        !c.holdNotices &&
        c.ready &&
        (b.top == null || b.top == 'home')) {
      skill = true;
      kind = 'subJob';
      step = TourStep('조합에서 보조 직업을 더할 수 있어!',
          opened: ('보조 직업', 'sub_job:${c.mainJob!.name}'),
          button: ('가 보기', () => _finishSubJob(go: true)));
    } else if (f == null &&
        c.trainingIntroPending &&
        !b.paused &&
        !c.holdNotices &&
        c.ready &&
        (b.top == null || b.top == 'home')) {
      // 훈련장 「새로 열렸어요」 카드 (한 번만, 예전 Lv.13 이상 계정도)
      skill = true;
      kind = 'training';
      step = TourStep(TrainingRules.openedLine,
          opened: ('훈련장', 'village_training'),
          button: ('알겠어', _finishTraining));
    } else if (f == null &&
        c.gardenIntroPending &&
        !b.paused &&
        !c.holdNotices &&
        c.ready &&
        (b.top == null || b.top == 'home')) {
      // 약초밭 「새로 열렸어요」 카드 (한 번만, 예전 Lv.9 이상 계정도)
      skill = true;
      kind = 'garden';
      step = TourStep(GardenRules.openedLine,
          opened: ('약초밭', 'village_garden'),
          button: ('알겠어', _finishGarden));
    } else if (f == null &&
        c.tavernIntroPending &&
        !b.paused &&
        !c.holdNotices &&
        c.ready &&
        (b.top == null || b.top == 'home')) {
      // 주점 「새로 열렸어요」 카드 (만남 장면 뒤 한 번)
      skill = true;
      kind = 'tavern';
      step = TourStep(TavernRules.openedLine,
          opened: ('주점', 'village_tavern'),
          button: ('알겠어', _finishTavern));
    } else if (f == null) {
      if (tourGlowSlot.value != null) tourGlowSlot.value = null;
    } else if (!b.paused && !c.holdNotices && c.ready) {
      step = _step(f);
      // 안내 앞에 「새로 열렸어요」 한 번
      // (능력치 안내는 튜토리얼처럼 바로 시작)
      if (step != null &&
          step.line.isNotEmpty &&
          f != Feature.stats &&
          !c.featureAnnounced(f)) {
        step = _openedStep(f);
      }
      if (step != null && step.wait) {
        if (_waitedTooLong('${f.name}:${step.line}')) {
          // 누를 곳을 끝내 못 찾음 → 그 안내는 끝(봤음). 한 번만
          if (_gaveUp.add('${f.name}:${step.line}')) unawaited(_finish(f));
          step = null;
        } else {
          _scheduleRetry('${f.name}:${step.line}');
        }
      }
      if (step != null) _scrollIntoView(f, step);
      if (step != null && step.line.isEmpty) step = null;
      if (step != null) kind = 'f:${f.name}';
    }
    if (step != null && !step.wait && _waitSig != null) {
      _waitSig = null;
      _waitTimer?.cancel();
    }
    // 첫 카드를 보여 주는 순간 「봤음」 저장 (이번 실행에서는 끝까지 이어 감)
    if (step != null && kind != null && !c.tourHeld(kind)) unawaited(c.beginTour(kind));
    if (!_same(step, _shown) || f != _shownFeature || skill != _skillMode) {
      setState(() {
        _shown = step;
        _shownFeature = f;
        _skillMode = skill;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        _queue();
        final step = _shown;
        final f = _shownFeature;
        if (_skillMode && step != null && c.skillIntroPending) {
          return Material(
            type: MaterialType.transparency,
            child: _TourView(step: step, onSkip: _finishSkill),
          );
        }
        if (_skillMode && step != null && c.shelterIntroPending) {
          return Material(
            type: MaterialType.transparency,
            child: _TourView(step: step, onSkip: _finishShelter),
          );
        }
        if (_skillMode && step != null && c.subJobIntroPending) {
          return Material(
            type: MaterialType.transparency,
            child: _TourView(step: step, onSkip: _finishSubJob),
          );
        }
        if (_skillMode && step != null && c.trainingIntroPending) {
          return Material(
            type: MaterialType.transparency,
            child: _TourView(step: step, onSkip: _finishTraining),
          );
        }
        if (_skillMode && step != null && c.gardenIntroPending) {
          return Material(
            type: MaterialType.transparency,
            child: _TourView(step: step, onSkip: _finishGarden),
          );
        }
        if (_skillMode && step != null && c.tavernIntroPending) {
          return Material(
            type: MaterialType.transparency,
            child: _TourView(step: step, onSkip: _finishTavern),
          );
        }
        if (step == null || f == null || c.pendingFeatureIntro != f) {
          return const SizedBox.shrink();
        }
        return Material(
          type: MaterialType.transparency,
          child: _TourView(
            step: step,
            onSkip: () => _finish(f),
          ),
        );
      },
    );
  }
}
