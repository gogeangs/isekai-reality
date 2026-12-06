import 'dart:async';
import '../../theme/game_sheet.dart';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';

import '../../app_controller.dart';
import '../../core/rules/rules.dart'
    show AskKind, Building, BuildingRules, GardenRules, GuildRules, JobRules, Npc, TrainingRules, VillageRules;
import '../../theme/app_colors.dart';
import '../../theme/ornaments.dart';
import '../../theme/top_notice.dart';
import '../bulssi/bulssi_bubble.dart';
import '../town/inn_screen.dart';
import '../town/shop_screen.dart';
import '../smithy/smithy_screen.dart';
import '../alchemy/alchemy_screen.dart';
import 'board_screen.dart';
import 'npc_request.dart' show askLook;
import 'shelter_screen.dart';
import 'garden_screen.dart';
import 'tavern_screen.dart';
import 'training_screen.dart';
import '../jobs/guild_screen.dart';
import '../act3/act3_screen.dart' show openJourney;
import '../act4/act4_screens.dart' show GuildHallScreen;

part 'village_screen/art.dart';
part 'village_screen/marks.dart';

/// 마을 시설 (묶음 35: 펫 쉼터 추가)
/// 묶음 51: 주점 (결말 뒤 만남 장면 다음 바로 열림, 그 전엔 빈 공터)
enum Facility { inn, shop, board, guild, smithy, alchemy, shelter, market, training, garden, tavern, guildhall }

/// 마을 탭을 열 때마다 1씩 (묶음 51: 마을 「방문」 — 만남 장면 · 거래소 완공을 방문마다 나눔)
final ValueNotifier<int> villageVisits = ValueNotifier<int>(0);

/// 시설 모아 보기 묶음 (쉬기·사고팔기 / 만들기 / 의뢰·직업 / 펫·마을)
enum FacilityGroup { rest, craft, work, pet }

class FacilityInfo {
  const FacilityInfo(this.facility, this.name, this.group, this.spot);

  final Facility facility;
  final String name;
  final FacilityGroup group;

  /// 마을 바탕(village_bg 1536×1024) 위 건물 자리: 가운데 x, 아래 y, 너비 (그림 픽셀)
  final ({double x, double y, double w}) spot;

  /// 묶음 51 #229: 거래소는 완공 전엔 공사 그림 한 장 (village_market_build)
  String get asset => facility == Facility.guildhall
      ? GuildRules.hallImage(1)
      : 'assets/images/village_${facility.name}.webp';

  /// 묶음 54: 건물 레벨업 단계 그림 (★1 은 [asset])
  String assetAt(int star) => facility == Facility.guildhall
      ? GuildRules.hallImage(star)
      : star >= 2 ? 'assets/images/village_${facility.name}_$star.webp' : asset;
  static const String marketBuild = 'assets/images/village_market_build.webp';

  /// 묶음 44 #225: 공사 중 그림 (1 터 닦기 · 2 뼈대 · 3 거의 완성)
  String buildAsset(int stage) => facility == Facility.market
      ? marketBuild
      : 'assets/images/village_${facility.name}_build$stage.webp';
}

/// 하단 메뉴 '마을' 탭 (묶음 35 개편 · 묶음 38 #211 전체 화면).
/// 마을 그림이 화면 전체를 채우고(높이에 맞춤), 처음부터 좌우로 끌어서 둘러본다.
/// 건물마다 아래에 작은 이름표(#212). 막(이별 전 · 2막 · 결말 뒤)마다 바탕이 바뀐다.
class VillageScreen extends StatefulWidget {
  const VillageScreen({super.key, required this.controller, this.visits});

  /// 묶음 80 #368: 안 열린 건물을 누를 때 위쪽 띠 글. 빈 「에 열려요」가 나오는 일이 없게
  static String lockNotice(Facility f,
      {required String label, required bool kingBeaten, bool building = false}) {
    // 주점 · 거래소는 잿빛 군주(본체)를 쓰러뜨린 뒤에 생긴다
    if ((f == Facility.tavern || f == Facility.market) && !kingBeaten) {
      return '잿빛 군주를 쓰러뜨리면 열려요';
    }
    if (f == Facility.market) return '아직 짓는 중이에요 · 완공은 조금 더 기다려 주세요';
    if (f == Facility.shelter) return building ? '첫 펫과 함께 완공돼요' : '첫 펫과 함께 열려요';
    if (label.trim().isEmpty) return building ? '조금 더 지나면 완공돼요' : '조금 더 지나면 열려요';
    return building ? '$label에 완공돼요' : '$label에 열려요';
  }

  final AppController controller;

  /// 마을 탭을 열 때마다 바뀌는 수 (앱에서는 [villageVisits]). 없으면 화면을 만들 때 한 번 들른 것으로
  final ValueListenable<int>? visits;

  /// 마을 바탕 크기 (그림 픽셀)
  static const Size art = Size(1536, 1024);

  /// 여명의 탑 자리 (바탕 그림 픽셀, 누를 수 없는 배경)
  static const Rect tower = Rect.fromLTWH(738, 12, 72, 195);

  /// 묶음 52 #243: 탑 오른쪽 뒤 빛의 다리 (이름표 자리, 그림 픽셀)
  static const Offset bridge = Offset(905, 150);

  /// 건물 3×3 묶음 (가운데 칸은 우물). 처음 들어올 때 이 가운데에 맞춘다
  static const Rect cluster = Rect.fromLTRB(565, 370, 975, 775);

  /// 건물 자리 (뒤쪽부터 그린다, 묶음 38 세로 화면용 바탕: 3×3 중 우물 뺀 8칸).
  /// 양옆 큰 공터 6곳은 새 건물 자리로 비워 둔다
  static const facilities = [
    FacilityInfo(Facility.alchemy, '연금술 공방', FacilityGroup.craft, (x: 635, y: 505, w: 132)),
    FacilityInfo(Facility.guild, '조합', FacilityGroup.work, (x: 770, y: 505, w: 132)),
    FacilityInfo(Facility.market, '거래소', FacilityGroup.rest, (x: 908, y: 505, w: 132)),
    FacilityInfo(Facility.inn, '여관', FacilityGroup.rest, (x: 635, y: 642, w: 132)),
    FacilityInfo(Facility.shop, '잡화상', FacilityGroup.rest, (x: 908, y: 642, w: 132)),
    FacilityInfo(Facility.smithy, '대장간', FacilityGroup.craft, (x: 635, y: 772, w: 132)),
    FacilityInfo(Facility.board, '의뢰 게시판', FacilityGroup.work, (x: 770, y: 772, w: 132)),
    FacilityInfo(Facility.shelter, '펫 쉼터', FacilityGroup.pet, (x: 908, y: 772, w: 132)),
    // 묶음 43 #228: 오른쪽 아래 말뚝 공터 가운데 (묶음 65 #258: 길 위에서 옮김)
    FacilityInfo(Facility.training, '훈련장', FacilityGroup.work, (x: 1272, y: 745, w: 140)),
    // 묶음 48 #230: 왼쪽 아래 말뚝 공터 가운데 (훈련장 맞은편, 묶음 65 #258: 길 위에서 옮김)
    FacilityInfo(Facility.garden, '약초밭', FacilityGroup.pet, (x: 342, y: 728, w: 140)),
    // 묶음 51 #242: 왼쪽 위 공터 (탑으로 가는 길 옆, 결말 뒤 만남 장면 다음에 생김)
    FacilityInfo(Facility.tavern, '주점', FacilityGroup.rest, (x: 405, y: 492, w: 150)),
    // 묶음 59 #246: 오른쪽 위 빈 터 (주점 맞은편, 4막 2장 「여기에 회관을 지어요」 뒤)
    FacilityInfo(Facility.guildhall, '길드 회관', FacilityGroup.work, (x: 1131, y: 492, w: 150)),
  ];

  static const groupNames = {
    FacilityGroup.rest: '쉬기 · 사고팔기',
    FacilityGroup.craft: '만들기',
    FacilityGroup.work: '의뢰 · 직업',
    FacilityGroup.pet: '펫 · 마을',
  };

  @override
  State<VillageScreen> createState() => _VillageScreenState();
}

class _VillageScreenState extends State<VillageScreen> {
  /// 묶음 73 #312: 위쪽 띠(제목 · 정령 줄)의 아래 끝 (화면 y). 빛의 다리 이름표가 그 밑으로 내려 붙는다
  final _topBand = ValueNotifier<double>(0);
  final _topKey = GlobalKey(debugLabel: 'villageTop');

  void _measureTop() {
    final box = _topKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize || !mounted) return;
    final bottom = box.localToGlobal(Offset(0, box.size.height)).dy;
    if ((bottom - _topBand.value).abs() > 0.5) _topBand.value = bottom;
  }

  AppController get controller => widget.controller;

  /// 소개 줄 (null 이면 소개 없음)
  int? _intro;

  /// 이번에 들어올 때의 한마디 (결말 뒤 탑 불꽃 · 이별 뒤 · 넓어진 마을)
  String? _moment;
  bool _lit = false;

  /// 묶음 44 #225: 이번에 완공 연출을 보여 줄 건물
  Set<Facility> _built = const {};

  /// 묶음 54: 이번에 레벨업 연출을 보여 줄 건물
  Set<Facility> _starred = const {};

  /// 탑 불꽃 연출을 다시 시작하는 번호 (방문마다)
  int _lightRun = 0;
  bool _meetShowing = false;

  @override
  void initState() {
    super.initState();
    final v = widget.visits;
    if (v == null) {
      _visit();
    } else {
      v.addListener(_onVisit);
    }
  }

  @override
  void dispose() {
    widget.visits?.removeListener(_onVisit);
    _topBand.dispose();
    super.dispose();
  }

  void _onVisit() {
    if (mounted) setState(_visit);
  }

  /// 마을에 들어올 때: 거래소 완공(만남 다음 방문) → 완공 연출 · 한마디 → 결말 뒤 탑 불꽃 → 만남 장면
  void _visit() {
    unawaited(controller.villageVisit());
    _moment = controller.villageMoment;
    final meet = controller.meetPending;
    _lit = controller.towerLightPending || meet;
    if (_lit) _lightRun++;
    final built = controller.builtPending;
    _built = {
      for (final f in Facility.values)
        if (built.contains(f.name)) f,
    };
    if (built.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        controller.markBuilt(built);
      });
    }
    // 묶음 54: 다 고친 건물 → 레벨업 연출 (한 번)
    final starred = controller.starPending;
    _starred = {
      for (final f in Facility.values)
        if (starred.contains(f.name)) f,
    };
    if (starred.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        controller.markStarSeen(starred);
        // 묶음 67: 다 고친 건물 마을 사람 한마디 (거래소 바르칸)
        for (final n in starred) {
          final b = BuildingRules.parse(n);
          if (b == null || !mounted) continue;
          final info = BuildingRules.info(b);
          final line = info.doneFor(controller.buildingStar(b));
          if (line != null) {
            showTopNotice(context, '${VillageRules.npc(info.npc).name} 「$line」', icon: Icons.storefront_rounded);
          }
        }
      });
    }
    if (_moment != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        controller.markVillageMoment();
      });
    }
    // 묶음 51 #242: 탑 불꽃이 켜진 뒤 화면이 탑 아래로 내려가며 만남 장면 (한 번)
    if (meet) {
      Future<void>.delayed(const Duration(milliseconds: 1400), () async {
        if (!mounted || _meetShowing || !controller.meetPending) return;
        _meetShowing = true;
        await Navigator.of(context).push(MaterialPageRoute<void>(
            fullscreenDialog: true,
            builder: (_) => MeetScreen(controller: controller)));
        _meetShowing = false;
        if (mounted) setState(() {});
      });
    }
  }

  /// 이 시설이 열렸는지 (안 열린 건물은 그림에는 두되 어둡게, 이름표 없음)
  bool _open(Facility f) => controller.facilityOpen(f.name);

  /// 마을 그림에 그리는 건물 (주점은 열린 뒤에만 — 그 전엔 빈 공터)
  List<FacilityInfo> get _shown => [
        for (final f in VillageScreen.facilities)
          // 묶음 80 #368: 주점 자리는 열리기 전에도 「건설 중」 이름표만 (빈 공터 그대로, 누르면 언제 열리는지)
          if ((f.facility != Facility.tavern || controller.tavernOpen || controller.villageAct >= 2) &&
              (f.facility != Facility.guildhall || controller.guildHallOpen))
            f,
      ];

  /// 묶음 44 #225: 안 열린 건물의 공사 단계 (1~3, 없으면 null)
  int? _stage(Facility f) => controller.buildStage(f.name);

  /// 묶음 54: 건물 단계 (★) · 고치는 중
  int _star(Facility f) => f == Facility.guildhall
      ? controller.guildHallStar
      : controller.buildingsOpen ? controller.facilityStar(f.name) : 1;
  bool _fixing(Facility f) => switch (BuildingRules.parse(f.name)) {
        final Building b? => controller.buildingsOpen && controller.buildingFixing(b),
        null => false,
      };

  /// 새 소식 (빨간 점): 게시판 보상 · 쉼터의 깨어날 알
  bool _news(Facility f) => switch (f) {
        Facility.board => controller.questRewardsReady > 0,
        Facility.shelter => controller.shelterOpen && (controller.readyEgg != null || controller.evoDot),
        // 묶음 48 #230: 다 자란 칸
        Facility.garden => controller.gardenReady > 0,
        // 묶음 86 #429: 다 끓은 가마솥
        Facility.alchemy => controller.alchemyReady,
        // 묶음 100 #527: 다 된 대장간 가공
        Facility.smithy => controller.smithyProcessReady,
        // 묶음 91 #453: 새로 온 동료
        Facility.tavern => controller.hasNewAllies,
        _ => false,
      };

  /// 묶음 43·48: 화면 밖 건물(훈련장·약초밭)이 완공되면 그쪽으로 맞춰 들어온다
  double? get _focusX {
    for (final f in const [Facility.garden, Facility.training]) {
      if (_built.contains(f)) {
        return VillageScreen.facilities.firstWhere((x) => x.facility == f).spot.x;
      }
    }
    return null;
  }

  /// 묶음 43 #228: 은은한 점 (오늘 하루 훈련 전)
  bool _soft(Facility f) =>
      f == Facility.training && controller.trainingDailyPending;

  /// 「!」: 큰 부탁은 금빛, 특별한 부탁은 보랏빛 별, 작은 부탁은 하늘빛 (빨간 점과 따로)
  /// 묶음 77 #350: 마을 사람 부탁은 의뢰 게시판 한 곳에만 (★ 부탁이 있으면 ★)
  AskKind? _ask(Facility f) {
    if (f != Facility.board) return null;
    AskKind? out;
    for (final n in Npc.values) {
      final k = controller.npcAskKind(n);
      if (k == null) continue;
      if (k == AskKind.special) return AskKind.special;
      out = AskKind.big;
    }
    return out;
  }

  List<FacilityInfo> get _openList => [
        for (final f in VillageScreen.facilities)
          if (_open(f.facility)) f,
      ];

  /// 정령 인사: 열린 시설만 말한다
  String get _greeting {
    if (!controller.featureOpen(Feature.board)) {
      return '어서 와! 마을에서 쉬고, 물건을 살 수 있어.';
    }
    return '어서 와! 마을에서 쉬고, 사고, 의뢰를 받을 수 있어.';
  }

  /// 안 열린 건물 이름표 뒤 글 (#212): 「Lv.7」 · 「첫 펫」
  String _lockLabel(Facility f) => switch (f) {
        Facility.smithy => 'Lv.${AppController.featureLevel[Feature.smithy]}',
        Facility.board => 'Lv.${AppController.featureLevel[Feature.board]}',
        Facility.alchemy => 'Lv.${AppController.featureLevel[Feature.alchemy]}',
        Facility.guild => 'Lv.${JobRules.awakenLevel}',
        Facility.shelter => '첫 펫',
        Facility.training => 'Lv.${TrainingRules.openLevel}',
        Facility.garden => 'Lv.${GardenRules.openLevel}',
        _ => '',
      };

  void _enter(FacilityInfo f) {
    // 묶음 75 #321: 안 열린 건물은 무슨 건물인지 감추고 「언제」만
    if (!_open(f.facility)) {
      final building = f.facility != Facility.market && _stage(f.facility) != null;
      showTopNotice(
          context,
          VillageScreen.lockNotice(f.facility,
              label: _lockLabel(f.facility), kingBeaten: controller.ashKingBeaten, building: building),
          icon: building || f.facility == Facility.market ? Icons.construction_rounded : Icons.lock_rounded);
      return;
    }
    final Widget page = switch (f.facility) {
      Facility.inn => InnScreen(controller: controller),
      Facility.shop => ShopScreen(controller: controller),
      Facility.smithy => SmithyScreen(controller: controller),
      Facility.alchemy => AlchemyScreen(controller: controller),
      Facility.guild => GuildScreen(controller: controller),
      Facility.shelter => ShelterScreen(controller: controller),
      Facility.training => TrainingScreen(controller: controller),
      Facility.garden => GardenScreen(controller: controller),
      Facility.tavern => TavernScreen(controller: controller),
      Facility.market => MarketScreen(controller: controller),
      Facility.guildhall => GuildHallScreen(controller: controller),
      _ => BoardScreen(controller: controller),
    };
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  Future<void> _showAll() => showGameSheet<void>(
        context: context,
      scroll: false,
        builder: (sheet) => SafeArea(
          child: ConstrainedBox(
           constraints: BoxConstraints(
               maxHeight: MediaQuery.sizeOf(sheet).height * 0.8),
           child: SingleChildScrollView(
           child: Padding(
            key: const Key('villageAll'),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('시설 모아 보기', style: AppText.title(19)),
                for (final g in FacilityGroup.values)
                  if (_openList.any((f) => f.group == g)) ...[
                    const SizedBox(height: 12),
                    Text(VillageScreen.groupNames[g]!,
                        style: AppText.title(14, color: AppColors.goldBright)),
                    const SizedBox(height: 6),
                    GridView.count(
                      crossAxisCount: 4,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 6,
                      crossAxisSpacing: 6,
                      childAspectRatio: 0.85,
                      children: [
                        for (final f in _openList.where((f) => f.group == g))
                          GestureDetector(
                            key: Key('villageAll_${f.facility.name}'),
                            onTap: () {
                              Navigator.of(sheet).pop();
                              _enter(f);
                            },
                            child: Column(children: [
                              Expanded(
                                child: Stack(children: [
                                  Positioned.fill(
                                    child: Image.asset(f.assetAt(_star(f.facility)),
                                        fit: BoxFit.contain,
                                        // 묶음 67: ★ 그림이 아직 없으면 ★1 그림
                                        errorBuilder: (_, __, ___) => Image.asset(f.asset,
                                            fit: BoxFit.contain, errorBuilder: (_, __, ___) => const SizedBox())),
                                  ),
                                  if (_news(f.facility))
                                    const Positioned(
                                        right: 4, top: 4, child: _RedDot()),
                                ]),
                              ),
                              Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Flexible(
                                      child: Text(f.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                              color: AppColors.text,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700)),
                                    ),
                                    if (_star(f.facility) >= 2)
                                      StarMark(
                                          key: Key('allStar_${f.facility.name}'),
                                          star: _star(f.facility)),
                                  ]),
                            ]),
                          ),
                      ],
                    ),
                  ],
              ],
            ),
          ),
        ),
        ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final pad = MediaQuery.paddingOf(context);
    final open = _openList;
    // 시설이 12곳 넘게 생기면 「전체 ○」 (예시 모드는 미리 보기)
    final many = open.length >= VillageRules.wideFrom || c.villageWide;
    if (_intro == null && c.villageIntroPending) {
      // 처음 들어올 때 소개 (한 번만, 건너뛰기 가능)
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _intro == null && c.villageIntroPending) {
          setState(() => _intro = 0);
          // 묶음 82 #383: 첫 줄을 보여 준 순간 「봤음」 (중간에 꺼도 다시 안 나옴)
          c.markVillageIntro();
        }
      });
    }
    final introLines = c.villageIntroLines;
    WidgetsBinding.instance.addPostFrameCallback((_) => _measureTop());
    return ColoredBox(
      color: AppColors.deepNight,
      child: Stack(children: [
        Positioned.fill(
          child: _VillageArt(
            key: const Key('villageArt'),
            act: c.villageAct,
            all: _shown,
            open: _open,
            news: _news,
            ask: _ask,
            soft: _soft,
            stage: _stage,
            built: _built,
            star: _star,
            fixing: _fixing,
            starred: _starred,
            // 묶음 43: 화면 밖 건물(훈련장)이 완공되면 그쪽으로 맞춰 들어온다
            focusX: _focusX,
            lockLabel: _lockLabel,
            lighting: _lit,
            lightRun: _lightRun,
            towerGlow: _intro != null,
            bottomPad: pad.bottom,
            onTap: _enter,
            // 묶음 52 #243: 탑 옆 빛의 다리 (Lv.21 · 결말 뒤 만남을 지나면)
            onBridge: c.act3Available ? () => openJourney(context, c) : null,
            topBand: _topBand,
          ),
        ),
        // 위쪽 버튼 뒤 살짝 어두운 그라데이션
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: pad.top + 120,
          child: const IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xB30B0D26), Color(0x000B0D26)],
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: 14,
          right: 14,
          top: pad.top + 6,
          child: Column(key: _topKey, children: [
            const OrnateTopBar(title: '마을'),
            const SizedBox(height: 6),
            SpiritBadgeRow(
                key: const Key('villageGreeting'), line: _moment ?? _greeting),
          ]),
        ),
        if (many)
          Positioned(
            right: 14,
            bottom: pad.bottom + 22,
            child: _AllButton(
                count: open.length,
                news: open.any((f) => _news(f.facility)),
                onTap: _showAll),
          ),
        if (_intro != null && _intro! < introLines.length)
          Positioned.fill(
            child: _IntroOverlay(
              line: introLines[_intro!],
              last: _intro == introLines.length - 1,
              onNext: () {
                if (_intro! < introLines.length - 1) {
                  setState(() => _intro = _intro! + 1);
                } else {
                  setState(() => _intro = introLines.length);
                  c.markVillageIntro();
                }
              },
              onSkip: () {
                setState(() => _intro = introLines.length);
                c.markVillageIntro();
              },
            ),
          ),
      ]),
    );
  }
}
