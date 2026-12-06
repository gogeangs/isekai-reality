import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math' as math;

import '../../theme/bench_feedback.dart';
import 'package:flutter/material.dart' hide Element;
import 'package:flutter/services.dart';

import '../../app_controller.dart';
import '../../core/format.dart';
import '../../core/rules/material_tints.dart';
import '../../core/rules/rules.dart';
import '../../data/sound/sfx.dart';
import '../../theme/app_colors.dart';
import '../../theme/ornaments.dart';
import '../../theme/top_notice.dart';
import '../town/material_view.dart';
import 'alchemy_screen.dart' show ProcessPanel, showBrewResult, PotionIcon;
import 'convert_panel.dart';

part 'workbench/cauldron.dart';
part 'workbench/shelf.dart';

/// 묶음 70 #297: 작업대에 무엇을 넣을지 (레시피 「채우기」 → 가마솥에 차례로)
class WorkbenchBus extends ChangeNotifier {
  /// 가마솥 번호 → 아직 끓이지 않고 넣어 둔 재료 (넣은 순서)
  final Map<int, List<MaterialId>> drafts = {};

  /// 묶음 75 #318: 「채우기」로 차례로 떨어뜨릴 재료 (가마솥마다)
  final Map<int, List<MaterialId>> queue = {};

  /// 보여 줄 판 (한 번 쓰면 비움)
  int? goTo;

  /// 지금 보고 있는 판
  int current = 0;

  void fill(int slot, List<MaterialId> put) {
    drafts[slot] = [];
    queue[slot] = [...put];
    goTo = slot;
    notifyListeners();
  }

  /// 옆 판으로 (‹ ›)
  void go(int page) {
    goTo = page;
    notifyListeners();
  }

  void changed() => notifyListeners();
}

/// 묶음 75 #318: 재료 선반 갈래
enum ShelfGroup {
  all('전체'),
  herb('약초·물'),
  mineral('광물'),
  monster('몬스터'),
  special('특산물');

  const ShelfGroup(this.label);
  final String label;

  static const Set<MaterialId> _herbWater = {
    MaterialId.dewHerb,
    MaterialId.riverPearl,
    MaterialId.twig,
    MaterialId.hardWood,
    MaterialId.sturdyKnot,
    MaterialId.herbExtract,
    MaterialId.shadeMushroom,
    MaterialId.poisonMushroom,
    MaterialId.moonMushroom,
    MaterialId.springPetal,
    MaterialId.summerPetal,
    MaterialId.autumnPetal,
    MaterialId.winterPetal,
    MaterialId.sunPollen,
    MaterialId.breezeBloom,
    MaterialId.herbSeed,
    MaterialId.flowerSeed,
    MaterialId.sporeSeed,
    MaterialId.glowSeed,
    MaterialId.sunDew,
    MaterialId.fallsPearl,
    MaterialId.elderBark,
  };

  static const Set<MaterialId> _mineral = {
    MaterialId.ironShard,
    MaterialId.ironIngot,
    MaterialId.manaOre,
    MaterialId.labyrinthStone,
    MaterialId.runeStone,
    MaterialId.roughGem,
    MaterialId.ancientShard,
    MaterialId.relicSeal,
    MaterialId.skyStone,
    MaterialId.cloudCrystal,
    MaterialId.frostCrystal,
    MaterialId.stardust,
    MaterialId.essence,
  };

  static ShelfGroup of(MaterialId m) {
    if (AlchemyRules.isAdditive(m)) return special;
    if (Materials.isHerb(m) || _herbWater.contains(m)) return herb;
    if (_mineral.contains(m) || m.name.startsWith('stone') || m.name.startsWith('gem')) return mineral;
    return monster;
  }
}

/// 묶음 75 #318: 지금 넣은 재료로 만들어질 물약 (아는 레시피로만 맞춤)
class BrewForecast {
  const BrewForecast(
      {this.id, this.quality, this.minutes, this.more = 0, this.next, this.partial = false, this.uses = const {}});

  /// 맞는 레시피 (없으면 null)
  final PotionId? id;
  final PotionQuality? quality;
  final int? minutes;

  /// 레시피 중간: 몇 개 더 · 다음에 넣을 것 (순서를 모르면 null)
  final int more;
  final MaterialId? next;
  final bool partial;

  /// 지금 레시피(들)에 쓰는 재료 — 선반에서 금테
  final Set<MaterialId> uses;

  bool get exact => id != null;
  bool get unknown => id == null && !partial;

  static BrewForecast of(AppController c, List<MaterialId> put) {
    final base = AlchemyRules.asRecipe([
      for (final x in put)
        if (!AlchemyRules.isAdditive(x)) x
    ]);
    final known = c.knownRecipes;
    Set<MaterialId> usesOf(Iterable<PotionId> ids) => {
          for (final id in ids)
            for (final m in AlchemyRules.info(id).recipe)
              if (m == MaterialId.herb) ...Materials.herbGroup else m,
          for (final id in ids)
            if (AlchemyRules.specialtyFor(id) case final sp?) sp,
        };
    if (base.isEmpty) return BrewForecast(partial: true, uses: usesOf(known.where(c.hasRecipeMats)));
    final m = AlchemyRules.match(base);
    if (m != null && known.contains(m.id)) {
      final q = AlchemyRules.qualityWith(m.id, perfect: m.perfect, put: put);
      return BrewForecast(id: m.id, quality: q, minutes: c.brewMinutesOf(m.id), uses: usesOf([m.id]));
    }
    // 레시피 중간: 만들어 본 레시피는 순서대로 앞부분이 같아야, 쪽지로만 아는 레시피는 재료 수만
    PotionId? best;
    var bestMore = 99;
    MaterialId? next;
    final cands = <PotionId>[];
    for (final id in known) {
      final rec = AlchemyRules.info(id).recipe;
      if (rec.length <= base.length) continue;
      bool fits;
      if (c.recipeDiscovered(id)) {
        fits = true;
        for (var i = 0; i < base.length; i++) {
          if (rec[i] != base[i]) fits = false;
        }
      } else {
        final left = [...rec];
        fits = base.every(left.remove);
      }
      if (!fits) continue;
      cands.add(id);
      final more = rec.length - base.length;
      if (more < bestMore) {
        bestMore = more;
        best = id;
        next = c.recipeDiscovered(id) ? rec[base.length] : null;
      }
    }
    if (best == null) return const BrewForecast();
    return BrewForecast(partial: true, more: bestMore, next: next, uses: usesOf(cands));
  }
}

/// 가마솥 그림의 물 높이 (그림 높이 비율, 묶음 72 큰 가마솥 그림)
const double _mouthY = 0.17;

/// 재료 그림의 대표 색 (그림이 없으면 이름으로 정한 색)
Color materialTint(MaterialId m) {
  final asset = Materials.info(m).asset;
  final name = asset.substring(asset.lastIndexOf('/') + 1, asset.length - 5);
  final v = kMaterialTint[name];
  if (v != null) return Color(v);
  final h = (m.name.hashCode % 360).abs().toDouble();
  return HSVColor.fromAHSV(1, h, 0.6, 0.9).toColor();
}

/// 넣은 재료로 섞인 물 색 (아무것도 없으면 맑은 물)
Color brewTint(List<MaterialId> put) {
  const water = Color(0xFF4FB7D6);
  if (put.isEmpty) return water;
  double r = 0, g = 0, b = 0;
  for (final m in put) {
    final c = materialTint(m);
    r += c.r;
    g += c.g;
    b += c.b;
  }
  final n = put.length;
  final mix = Color.from(alpha: 1, red: r / n, green: g / n, blue: b / n);
  return Color.lerp(water, mix, math.min(0.85, 0.45 + n * 0.1))!;
}

/// 작업대: 가마솥 1..n → 증류기(가공) → 변환 제단(변환) → 「가마솥 하나 더」. 옆으로 넘긴다
class AlchemyWorkbench extends StatefulWidget {
  const AlchemyWorkbench({super.key, required this.controller, required this.bus});

  final AppController controller;
  final WorkbenchBus bus;

  @override
  State<AlchemyWorkbench> createState() => _AlchemyWorkbenchState();
}

class _AlchemyWorkbenchState extends State<AlchemyWorkbench> {
  AppController get c => widget.controller;
  late int _page = _firstPage();
  late final PageController _pages = PageController(initialPage: _page);

  /// 다 끓은 가마솥부터
  int _firstPage() {
    final go = widget.bus.goTo;
    if (go != null) {
      widget.bus.goTo = null;
      return go;
    }
    for (var i = 0; i < c.cauldronCount; i++) {
      if (c.brewReady(i)) return i;
    }
    return 0;
  }

  @override
  void initState() {
    super.initState();
    widget.bus.addListener(_onBus);
  }

  @override
  void dispose() {
    widget.bus.removeListener(_onBus);
    _pages.dispose();
    super.dispose();
  }

  void _onBus() {
    final go = widget.bus.goTo;
    if (go != null && _pages.hasClients) {
      widget.bus.goTo = null;
      _pages.animateToPage(go, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
    }
    if (mounted) setState(() {});
  }

  int get _count => c.cauldronCount + 2 + (c.cauldronGold != null ? 1 : 0);

  String _label(int i) {
    final n = c.cauldronCount;
    if (i < n) {
      final b = c.alchemy.brews[i];
      if (b == null) return '가마솥 ${i + 1} · 비어 있어요';
      if (c.brewReady(i)) return '가마솥 ${i + 1} · 다 끓었어요!';
      final left = b.readyAt.difference(c.now);
      final t = left.inMinutes >= 60 ? '${left.inHours}시간 ${left.inMinutes % 60}분' : '${left.inMinutes + 1}분';
      return '가마솥 ${i + 1} · 끓는 중 $t 남음';
    }
    if (i == n) return '증류기 · 가공';
    if (i == n + 1) return '변환 제단 · 변환';
    return '가마솥 하나 더';
  }

  @override
  Widget build(BuildContext context) {
    final n = c.cauldronCount;
    final count = _count;
    if (_page >= count) _page = count - 1;
    widget.bus.current = _page;
    // 묶음 99 #508: 모든 판 위에 같은 머리 「‹ 이름 ›」 (가마솥은 「‹ 가마솥 1 / 3 ›」 + 점) — 넘겨도 화살표는 그 자리.
    // 그림은 화면 너비의 약 60% (큰 아이폰 약 230 · SE 약 200), 같은 상자 · 같은 아래 줄
    final art = math.min(MediaQuery.sizeOf(context).width * 0.54, 230.0);
    final head = _PageHead(
      bus: widget.bus,
      page: _page,
      pages: count,
      label: _page < n ? '가마솥 ${_page + 1} / $n' : _label(_page),
      dots: _page < n
          ? Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 0; i < n; i++)
                GestureDetector(
                  onTap: () => widget.bus.go(i),
                  child: Container(
                    key: Key('benchDot_$i'),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: i == _page ? 16 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: c.alchemy.brews[i] != null
                          ? AppColors.goldBright
                          : i == _page
                              ? AppColors.gold
                              : AppColors.gold.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(4),
                      boxShadow: c.alchemy.brews[i] != null
                          ? const [BoxShadow(color: Color(0xCCFFD86B), blurRadius: 6)]
                          : null,
                    ),
                  ),
                ),
            ])
          : null,
    );
    return Column(children: [
      head,
      Expanded(child: _pagesView(n, count, art)),
    ]);
  }

  Widget _pagesView(int n, int count, double art) {
    return PageView(
      key: const Key('benchPages'),
      controller: _pages,
      onPageChanged: (i) => setState(() {
        _page = i;
        widget.bus.current = i;
      }),
      children: [
        for (var i = 0; i < n; i++)
          _CauldronPage(key: Key('cauldronPage_$i'), controller: c, slot: i, bus: widget.bus, art: art),
        _StationPage(
          size: art,
          label: _label(n),
          art: 'alchemy_still',
          fallback: 'icon_alchemy',
          child: ProcessPanel(controller: c),
        ),
        _StationPage(
          size: art,
          label: _label(n + 1),
          art: 'alchemy_altar',
          fallback: 'icon_convert_table',
          child: ConvertPanel(controller: c),
        ),
        if (c.cauldronGold != null)
          _StationPage(
            size: art,
            label: _label(n + 2),
            art: 'alchemy_cauldron',
            fallback: 'icon_alchemy',
            dim: true,
            child: _BuyPage(controller: c),
          ),
      ],
    );
  }
}

/// 판 머리: ‹ 이름 › (증류기 · 변환 제단 · 가마솥 하나 더)
class _PageHead extends StatelessWidget {
  const _PageHead({required this.bus, required this.page, required this.pages, required this.label, this.dots});

  final WorkbenchBus bus;
  final int page;
  final int pages;
  final String label;

  /// 가마솥 판의 점 (다른 판은 null — 높이는 같게)
  final Widget? dots;

  @override
  Widget build(BuildContext context) => SizedBox(
        key: const Key('benchHead'),
        height: 58,
        child: Row(children: [
          _Arrow(key: const Key('benchPrev'), left: true, onTap: page > 0 ? () => bus.go(page - 1) : null),
          Expanded(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(label,
                    key: const Key('benchLabel'),
                    maxLines: 1,
                    textAlign: TextAlign.center,
                    style: AppText.title(16, color: AppColors.goldBright)),
              ),
              const SizedBox(height: 5),
              SizedBox(height: 8, child: dots),
            ]),
          ),
          _Arrow(key: const Key('benchNext'), left: false, onTap: page < pages - 1 ? () => bus.go(page + 1) : null),
        ]),
      );
}

/// 둥근 ‹ › 단추 (누르는 칸 44)
class _Arrow extends StatelessWidget {
  const _Arrow({super.key, required this.left, this.onTap});

  final bool left;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 44,
        height: 44,
        child: IconButton(
          onPressed: onTap,
          style: IconButton.styleFrom(backgroundColor: const Color(0x990B0D26)),
          icon: Icon(left ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
              color: onTap == null ? AppColors.textMuted.withValues(alpha: 0.4) : AppColors.goldBright),
        ),
      );
}

/// 그림이 있으면 그 그림, 없으면 대신 그림
Widget _art(String name, String fallback, double size) => Image.asset(
      'assets/images/$name.webp',
      width: size,
      height: size,
      errorBuilder: (_, __, ___) => Image.asset('assets/images/$fallback.webp',
          width: size,
          height: size,
          errorBuilder: (_, __, ___) => Icon(Icons.science_rounded, size: size * 0.6, color: AppColors.goldBright)),
    );

class _StationPage extends StatefulWidget {
  const _StationPage({
    required this.size,
    required this.label,
    required this.art,
    required this.fallback,
    required this.child,
    this.dim = false,
  });

  /// 그림 상자 (모든 판이 같은 크기 · 같은 아래 줄, #508)
  final double size;
  final String label;
  final String art;
  final String fallback;
  final Widget child;
  final bool dim;

  @override
  State<_StationPage> createState() => _StationPageState();
}

class _StationPageState extends State<_StationPage> {
  /// 묶음 101 #528: 무대 그림 (일을 시작하면 재료가 이쪽으로 날아감)
  final _artKey = GlobalKey();

  @override
  Widget build(BuildContext context) => BenchStage(art: _artKey, child: ListView(
        key: Key('stationScroll_${widget.art}'),
        padding: const EdgeInsets.symmetric(horizontal: 2),
        children: [
          Center(
            child: KeyedSubtree(
              key: _artKey,
              child: SizedBox(
                key: Key('benchArt_${widget.art}'),
                width: widget.size,
                height: widget.size,
                child: Opacity(opacity: widget.dim ? 0.45 : 1, child: _art(widget.art, widget.fallback, widget.size)),
              ),
            ),
          ),
          const SizedBox(height: 8),
          widget.child,
        ],
      ));
}

class _BuyPage extends StatelessWidget {
  const _BuyPage({required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final gold = c.cauldronGold!;
    return FrameButton(
      key: const Key('buyCauldron'),
      label: '가마솥 하나 더 · 금화 ${comma(gold)}'
          '${c.cauldronStone > 0 ? ' + 미궁 석재 ${c.cauldronStone}' : ''}',
      gameIcon: 'gold',
      height: 46,
      onPressed: () async {
        final ok = await c.buyCauldron();
        if (!context.mounted) return;
        showTopNotice(context, ok ? '가마솥이 하나 늘었어요!' : '금화나 재료가 모자라요.');
      },
    );
  }
}
