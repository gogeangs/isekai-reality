import 'package:flutter/material.dart';
import '../../theme/game_sheet.dart';

import '../../app_controller.dart';
import '../../core/format.dart';
import '../../core/models/pet_state.dart';
import '../../core/models/player_state.dart';
import '../../core/rules/rules.dart';
import '../../data/storage/record_store.dart';
import '../../theme/app_colors.dart';
import '../../theme/ornaments.dart';
import '../codex/codex_page.dart';
import '../codex/codex_screen.dart' show titleIcon;
import '../records/records_screen.dart';
import '../jobs/skill_icon.dart' show JobEmblem;
import '../../theme/top_notice.dart';
import 'avatar_picker.dart';

/// 지금은 직업이 없다 (각성 기능에서 정하기로 미룸)
const String kNoJobLabel = '견습 각성자';

/// 프로필 카드: 그림·이름·레벨·직업·정령·대표 칭호.
/// 나중에 친구·거래에서 다른 사람에게 보여 줄 카드로 그대로 쓴다 (지금은 나만 봄).
class ProfileCard extends StatelessWidget {
  const ProfileCard({
    super.key,
    required this.name,
    required this.level,
    required this.look,
    required this.spiritKind,
    required this.spiritName,
    this.title,
    this.job = kNoJobLabel,
    this.onEditName,
    this.pet,
    this.aura,
    this.jobId,
    this.face = '',
    this.onEditFace,
  });

  /// 프로필 사진 그림 이름 (빈 값이면 주인공 얼굴) · 누르면 고르기 (내 카드만)
  final String face;
  final VoidCallback? onEditFace;

  /// 나의 기운 (주 속성. 없으면 줄 없음)
  final String? aura;

  /// 주 직업 (직업 문장)
  final JobId? jobId;

  /// 정령이 떠난 뒤 데리고 다니는 펫 (그때 [spiritName] 은 처음 함께한 정령)
  final Pet? pet;

  /// 이름 옆 연필 (없으면 연필을 그리지 않는다. 다른 사람 카드에서는 null)
  final VoidCallback? onEditName;

  final String name;
  final int level;
  final HeroLook look;
  final SpiritKind spiritKind;
  final String spiritName;
  final String? title;
  final String job;

  @override
  Widget build(BuildContext context) {
    return OrnatePanel(
      highlight: true,
      child: Row(children: [
        Semantics(
          button: onEditFace != null,
          label: onEditFace != null ? '프로필 사진 바꾸기' : null,
          child: GestureDetector(
            key: const Key('profileFace'),
            onTap: onEditFace,
            child: SizedBox(
              width: 92,
              height: 92,
              child: Stack(clipBehavior: Clip.none, children: [
                Container(
                  width: 92,
                  height: 92,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.goldBright, width: 2),
                    color: const Color(0xFF1A1D4A),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: AvatarFace(
                      face: face,
                      look: look,
                      fallback: const Icon(Icons.person_rounded, size: 56)),
                ),
                // 작은 연필
                if (onEditFace != null)
                  Positioned(
                    right: -2,
                    bottom: 0,
                    child: Container(
                      key: const Key('profileFaceEdit'),
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.abyss,
                        border:
                            Border.all(color: AppColors.goldBright, width: 1.4),
                      ),
                      child: const Icon(Icons.edit_rounded,
                          size: 14, color: AppColors.goldBright),
                    ),
                  ),
              ]),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Text('Lv.$level', style: AppText.level(18)),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(name,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.title(19, color: AppColors.text)),
                ),
                if (onEditName != null)
                  IconButton(
                    onPressed: onEditName,
                    tooltip: '이름 바꾸기',
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints:
                        const BoxConstraints(minWidth: 30, minHeight: 30),
                    icon: const Icon(Icons.edit_rounded,
                        size: 18, color: AppColors.goldBright),
                  ),
              ]),
              const SizedBox(height: 2),
              Text(title ?? '새내기 각성자',
                  style: const TextStyle(
                      color: AppColors.goldBright,
                      fontSize: 14,
                      fontWeight: FontWeight.w700)),
              // 직업이 없으면(직업 각성 전) 줄을 보이지 않는다
              if (job != kNoJobLabel)
                Row(mainAxisSize: MainAxisSize.min, children: [
                  if (jobId != null) ...[
                    JobEmblem(jobId!, size: 20),
                    const SizedBox(width: 4),
                  ],
                  Flexible(
                    child: Text('직업 · $job',
                        style: const TextStyle(
                            color: AppColors.textMuted, fontSize: 12)),
                  ),
                ]),
              if (aura != null)
                Text('나의 기운 · $aura',
                    key: const Key('profileAura'),
                    style: const TextStyle(
                        color: AppColors.textMuted, fontSize: 12)),
              // 함께하는 펫 · 처음 함께한 정령 줄은 뺌 (펫은 아래 「내 펫」, 정령은 기록에)
            ],
          ),
        ),
      ]),
    );
  }
}

String portraitAsset(HeroLook look) => look == HeroLook.female
    ? 'assets/images/portrait_female.webp'
    : 'assets/images/portrait_male.webp';

/// 프로필 사진 (게임 속 그림). 빈 값 · 모르는 모양 · 그림 없음이면 주인공 얼굴
class AvatarFace extends StatelessWidget {
  const AvatarFace(
      {super.key, required this.face, required this.look, this.fallback});

  final String face;
  final HeroLook look;
  final Widget? fallback;

  @override
  Widget build(BuildContext context) {
    final hero = switch (face) {
      'portrait_female' => HeroLook.female,
      'portrait_male' => HeroLook.male,
      _ => null,
    };
    if (hero != null || face.isEmpty || !kFaceStem.hasMatch(face)) {
      return PortraitFace(look: hero ?? look, fallback: fallback);
    }
    return Image.asset('assets/images/$face.webp',
        key: Key('avatar_$face'),
        fit: BoxFit.cover,
        // 사람 얼굴 그림은 머리 쪽, 펫 · 배지는 가운데
        alignment: face.startsWith('npc_')
            ? const Alignment(0, -0.5)
            : Alignment.center,
        errorBuilder: (_, __, ___) =>
            PortraitFace(look: look, fallback: fallback));
  }
}

/// 파티 · 길드 줄의 작은 얼굴 동그라미
class SocialFace extends StatelessWidget {
  const SocialFace({super.key, required this.face, this.size = 30});

  final String face;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xFF1A1D4A),
          border: Border.all(
              color: AppColors.gold.withValues(alpha: 0.7), width: 1.2),
        ),
        clipBehavior: Clip.antiAlias,
        child: AvatarFace(
            face: face,
            look: HeroLook.male,
            fallback: Icon(Icons.person_rounded,
                size: size * 0.8, color: AppColors.goldBright)),
      );
}

/// 동그라미 안에 얼굴이 가운데 오게 (머리가 위쪽 절반, 손은 잘려도 됨).
/// 그림은 768×768, 얼굴 가운데: 남 (400, 255) · 여 (445, 315)
class PortraitFace extends StatelessWidget {
  const PortraitFace({super.key, required this.look, this.fallback});

  final HeroLook look;
  final Widget? fallback;

  static const zoom = 1.7;

  /// 그림 속 얼굴 가운데 (그림 폭 · 높이 비율). 새 그림이 오면 여기만 맞추면 됨
  static Offset faceOf(HeroLook look) => look == HeroLook.female
      ? const Offset(445 / 768, 315 / 768)
      : const Offset(390 / 768, 300 / 768); // #564 새 그림 (머리 위 여백) — 머리가 잘리지 않게 눈으로 맞춤

  /// #564 그림 윗변이 동그라미 안에 보이지 않게: 그림 위쪽 이만큼(비율)은 늘 동그라미 밖
  static const double topHidden = 0.06;

  /// 동그라미(한 변 [s]) 안에서 그림의 왼쪽 · 위 자리
  static Offset placeOf(HeroLook look, double s) {
    final big = s * zoom;
    final f = faceOf(look);
    // 얼굴을 동그라미 가운데에서 조금 위(머리가 위쪽 절반)로, 그림 밖이 보이지 않게
    final left = (s / 2 - f.dx * big).clamp(s - big, 0.0);
    final top = (s * 0.42 - f.dy * big).clamp(s - big, -topHidden * big);
    return Offset(left, top);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final s =
            box.biggest.shortestSide.isFinite ? box.biggest.shortestSide : 48.0;
        final big = s * zoom;
        final at = placeOf(look, s);
        final left = at.dx, top = at.dy;
        return ClipRect(
          child: SizedBox(
            width: s,
            height: s,
            child: Stack(clipBehavior: Clip.hardEdge, children: [
              Positioned(
                key: const Key('portraitFace'),
                left: left,
                top: top,
                width: big,
                height: big,
                child: Image.asset(portraitAsset(look),
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) =>
                        fallback ??
                        const Icon(Icons.person_rounded,
                            color: AppColors.goldBright)),
              ),
            ]),
          ),
        );
      });
}

/// 왼쪽 위 프로필 버튼: 얼굴 동그라미 + Lv.
class ProfileButton extends StatelessWidget {
  const ProfileButton(
      {super.key,
      required this.look,
      required this.level,
      this.onTap,
      this.dot = false,
      this.face = ''});

  /// 도감에 새 칸 (빨간 점)
  final bool dot;

  final HeroLook look;
  final int level;

  /// 프로필 사진 그림 이름
  final String face;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '프로필',
      child: GestureDetector(
        onTap: onTap,
        child: SizedBox(
          width: 48,
          height: 54,
          child: Stack(alignment: Alignment.topCenter, children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF1A1D4A),
                border: Border.all(color: AppColors.goldBright, width: 1.5),
                boxShadow: [
                  BoxShadow(
                      color: AppColors.gold.withValues(alpha: 0.4),
                      blurRadius: 8),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: AvatarFace(face: face, look: look),
            ),
            Positioned(
              bottom: 0,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 5, vertical: 0.5),
                decoration: BoxDecoration(
                  color: AppColors.abyss,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.gold, width: 1),
                ),
                child: Text('Lv.$level',
                    style: AppText.level(12, color: AppColors.goldBright)),
              ),
            ),
            if (dot)
              Positioned(
                top: 0,
                right: 0,
                child: Container(
                  key: const Key('profileDot'),
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE5484D),
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.abyss, width: 1.5),
                  ),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

/// 오른쪽 위 설정 톱니바퀴
class SettingsButton extends StatelessWidget {
  const SettingsButton({super.key, this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        // 우편 버튼과 같은 모양
        color: const Color(0xCC14163A),
        border: Border.all(color: AppColors.gold, width: 1.5),
      ),
      child: SizedBox.square(
        dimension: 44,
        child: IconButton(
          onPressed: onTap,
          tooltip: '설정',
          padding: EdgeInsets.zero,
          // 금 톱니 그림 (없으면 글꼴 아이콘)
          icon: Image.asset('assets/images/icon_settings.webp',
              width: 26,
              height: 26,
              errorBuilder: (_, __, ___) => const Icon(Icons.settings_rounded,
                  color: AppColors.goldBright, size: 24)),
        ),
      ),
    );
  }
}

/// 프로필 화면: 정보(카드·대표 칭호·장비·이름) | 기록
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final c = widget.controller;
    return Scaffold(
      backgroundColor: AppColors.deepNight,
      body: NightBackground(
        header: true,
        child: ListenableBuilder(
          listenable: c,
          builder: (context, _) {
            final p = c.player;
            final equipped = c.equippedTitle;
            return Padding(
              padding: EdgeInsets.fromLTRB(14, top + 6, 14, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  OrnateTopBar(
                    title: '프로필',
                    onBack: () => Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(height: 8),
                  ProfileCard(
                    name: c.profile.name,
                    level: p.level.level,
                    look: c.profile.look,
                    spiritKind: c.profile.spiritKind,
                    spiritName: c.firstSpiritName,
                    pet: c.voicePet,
                    aura: c.mainElement?.label,
                    jobId: c.mainJob,
                    // 주 직업(보조는 작게)
                    // 짝 이름 (보조 앞말 + 주 직업, 숨은 짝은 그 이름)
                    job: c.pairName ?? c.mainJobLabel ?? kNoJobLabel,
                    title: equipped == null
                        ? null
                        : TitleRules.info(equipped).name,
                    onEditName: () => _rename(context, c),
                    face: c.avatarFace,
                    onEditFace: () => showAvatarPicker(context, c),
                  ),
                  // 오늘 사냥 수 (지도 위 박스에서 옮김, 한도는 보여 주지 않음)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                        '오늘 사냥 ${p.today?.fieldMonstersPurified ?? 0}마리',
                        key: const Key('huntToday'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            color: AppColors.textMuted, fontSize: 12)),
                  ),
                  // 지친 상태: 정령(펫)의 한마디
                  if (c.tired)
                    const Padding(
                      padding: EdgeInsets.only(top: 6),
                      child: Row(
                        key: Key('tiredStatus'),
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.bedtime_rounded,
                              size: 16, color: Color(0xFFF2B0B0)),
                          SizedBox(width: 4),
                          Flexible(
                            child: Text('지친 상태 · 「${AppController.tiredLine}」',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                    color: Color(0xFFF7D2D2), fontSize: 12)),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 8),
                  _Tabs(
                    labels: const ['정보', '기록'],
                    index: _tab,
                    onTap: (i) => setState(() => _tab = i),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: _tab == 0
                        ? _InfoTab(controller: c, player: p, equipped: equipped)
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (c.receivedLetters.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: FrameButton(
                                    label:
                                        '${c.firstSpiritName}의 편지 ${c.receivedLetters.length}통',
                                    icon: Icons.mail_rounded,
                                    height: 42,
                                    onPressed: () => _showLetters(context, c),
                                  ),
                                ),
                              Expanded(
                                  child: RecordsScreen(
                                      player: p,
                                      embedded: true,
                                      prophecy: c.prophecyPieces,
                                      kingStory: c.kingStories,
                                      skyStones: c.skyInscriptions,
                                      npcStories: c.npcStories,
                                      trial: c.trainingOpen || c.trialEver > 0
                                          ? (
                                              week: c.trialBestThisWeek,
                                              ever: c.trialEver,
                                            )
                                          : null,
                                      memory: switch (c.spiritMemory) {
                                        final m? => (
                                            name: c.firstSpiritName,
                                            met: m.met,
                                            days: m.days,
                                            monsters: m.monsters,
                                          ),
                                        null => null,
                                      })),
                            ],
                          ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _InfoTab extends StatelessWidget {
  const _InfoTab(
      {required this.controller, required this.player, this.equipped});

  final AppController controller;
  final PlayerState player;
  final TitleId? equipped;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        // 「내 펫 ○마리」 버튼은 뺌 (상태 화면 「내 펫」 격자로)
        // 얻은 칭호만, 새로 얻은 것이 맨 위. 전체 개수·얻는 방법은 숨김
        // 도감은 여기서 (몬스터 ○ · 펫 ○)
        _CodexButton(controller: c),
        const SizedBox(height: 10),
        _Section(title: '칭호', children: [
          KText(
              key: const Key('titleCount'),
              '얻은 칭호를 누르면 대표 칭호로 걸어요. '
              '얻은 칭호 ${player.titles.length}개',
              style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
          const SizedBox(height: 6),
          _TitleList(controller: c, equipped: equipped),
        ]),
      ],
    );
  }
}

/// 얻은 칭호 목록. 처음 보는 칭호는 한 번 살짝 빛난다
class _TitleList extends StatefulWidget {
  const _TitleList({required this.controller, this.equipped});

  final AppController controller;
  final TitleId? equipped;

  @override
  State<_TitleList> createState() => _TitleListState();
}

class _TitleListState extends State<_TitleList> {
  /// 이번에 처음 보여 주는 칭호 (이 화면에 있는 동안만 빛남)
  final Set<TitleId> _fresh = {};

  void _markFresh() {
    final c = widget.controller;
    final fresh = [
      for (final t in c.player.titles)
        if (c.titleIsNewInList(t)) t
    ];
    if (fresh.isEmpty) return;
    _fresh.addAll(fresh);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) c.markTitlesListed();
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    _markFresh();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final id in c.titlesNewestFirst)
          _TitleRow(
            key: Key('title_${id.name}'),
            info: TitleRules.info(id),
            earned: true,
            equipped: id == widget.equipped,
            glow: _fresh.contains(id),
            onTap: () => c.setEquippedTitle(id),
          ),
      ],
    );
  }
}

/// 칭호 한 줄: 이름 + 어떻게 얻었는지. 처음 보면 금빛으로 한 번 빛난다
class _TitleRow extends StatelessWidget {
  const _TitleRow({
    super.key,
    required this.info,
    required this.earned,
    required this.equipped,
    this.glow = false,
    this.onTap,
  });

  final TitleInfo info;
  final bool earned;
  final bool equipped;
  final bool glow;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: glow ? 1 : 0, end: 0),
          duration: const Duration(milliseconds: 1800),
          curve: Curves.easeOut,
          builder: (context, g, child) => g <= 0
              ? child!
              : DecoratedBox(
                  key: const Key('titleGlow'),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: [
                      BoxShadow(
                          color:
                              AppColors.goldBright.withValues(alpha: 0.7 * g),
                          blurRadius: 14 * g,
                          spreadRadius: 1.5 * g),
                    ],
                  ),
                  child: child,
                ),
          child: Opacity(
            opacity: earned ? 1 : 0.55,
            child: Container(
              margin: const EdgeInsets.only(top: 6),
              padding: const EdgeInsets.fromLTRB(8, 6, 10, 6),
              decoration: BoxDecoration(
                color: equipped
                    ? const Color(0x55E8B04A)
                    : const Color(0x66101333),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                    color: equipped
                        ? AppColors.goldBright
                        : AppColors.gold.withValues(alpha: 0.3)),
              ),
              child: Row(children: [
                SizedBox(
                  width: 38,
                  height: 38,
                  child: Image.asset(
                      'assets/images/${TitleRules.asset(info.id)}.webp',
                      errorBuilder: (_, __, ___) => Icon(titleIcon(info.id),
                          color: earned
                              ? AppColors.goldBright
                              : AppColors.textMuted)),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(earned ? info.name : '???',
                          style: AppText.title(14,
                              color: earned
                                  ? AppColors.text
                                  : AppColors.textMuted)),
                      KText(earned ? info.hint : '얻는 방법: ${info.hint}',
                          style: const TextStyle(
                              color: AppColors.textMuted, fontSize: 12)),
                    ],
                  ),
                ),
                if (equipped)
                  const Text('대표',
                      style: TextStyle(
                          color: AppColors.goldBright,
                          fontSize: 12,
                          fontWeight: FontWeight.w800)),
              ]),
            ),
          ),
        ),
      );
}

/// 이름 바꾸기 (첫 1회 무료 / 금화)
Future<void> _rename(BuildContext context, AppController c) async {
  final cost = c.renameCost;
  final name = await showDialog<String>(
    context: context,
    builder: (_) => RenameDialog(
      initial: c.profile.name,
      cost: cost,
      taken: c.nameTaken,
    ),
  );
  if (name == null || !context.mounted) return;
  if (name.trim().isEmpty || name.trim() == c.profile.name) return;
  final ok = await c.renameHero(name);
  if (!context.mounted) return;
  showTopNotice(context,
      ok ? '${josa(name.trim(), '으로/로')} 바꿨어요.' : '금화가 모자라요. (금화 $cost)');
}

/// 이름 바꾸기 창: 금테 팝업, 가격 뱃지, 칸 안 글자 수
/// 중복 알림, 바꾸지 않았거나 중복이면 [저장] 흐리게. 키보드 바로 위에 붙는다.
class RenameDialog extends StatefulWidget {
  const RenameDialog({
    super.key,
    required this.initial,
    required this.cost,
    required this.taken,
    this.maxLength = 10,
  });

  final String initial;
  final int cost;
  final bool Function(String) taken;
  final int maxLength;

  @override
  State<RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<RenameDialog> {
  late final TextEditingController _text =
      TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _close([String? v]) {
    hideKeyboard();
    Navigator.of(context).pop(v);
  }

  @override
  Widget build(BuildContext context) {
    final v = _text.text.trim();
    final dup = v != widget.initial && widget.taken(v);
    final bad = NameRules.banned(v);
    final canSave = v.isNotEmpty && v != widget.initial && !dup && !bad;
    return GameAlert(
      alignment: Alignment.bottomCenter,
      title: Column(mainAxisSize: MainAxisSize.min, children: [
        Text('이름 바꾸기', maxLines: 1, style: AppText.title(19)),
        const SizedBox(height: 8),
        Container(
          key: const Key('renameCost'),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            gradient: kGoldGradient,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            widget.cost == 0 ? '처음 한 번은 무료' : '금화 ${comma(widget.cost)}',
            style: const TextStyle(
                color: AppColors.goldInk,
                fontSize: 14,
                fontWeight: FontWeight.w800),
          ),
        ),
      ]),
      content: TextField(
        key: const Key('renameField'),
        controller: _text,
        autofocus: true,
        maxLength: widget.maxLength,
        onChanged: (_) => setState(() {}),
        onSubmitted: (_) => canSave ? _close(_text.text) : null,
        style: const TextStyle(color: AppColors.text, fontSize: 16),
        cursorColor: AppColors.goldBright,
        decoration: InputDecoration(
          isDense: true,
          filled: true,
          fillColor: const Color(0xFF0F1433),
          counterText: '',
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          suffixIcon: Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Text('${_text.text.characters.length}/${widget.maxLength}',
                style:
                    const TextStyle(color: AppColors.textMuted, fontSize: 14)),
          ),
          suffixIconConstraints:
              const BoxConstraints(minWidth: 0, minHeight: 0),
          errorText: bad
              ? NameRules.bannedMessage
              : dup
                  ? '이미 쓰는 이름이에요'
                  : null,
          errorStyle: const TextStyle(
              color: Color(0xFFFF6B6B), fontWeight: FontWeight.w700),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide:
                BorderSide(color: AppColors.gold.withValues(alpha: 0.55)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide:
                const BorderSide(color: AppColors.goldBright, width: 1.6),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: Color(0xFFFF6B6B)),
          ),
          focusedErrorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: Color(0xFFFF6B6B), width: 1.6),
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: _close, child: const Text('그만두기')),
        TextButton(
          key: const Key('renameSave'),
          onPressed: canSave ? () => _close(_text.text) : null,
          child: const Text('저장'),
        ),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: OrnatePanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: AppText.title(16)),
              const SizedBox(height: 8),
              ...children,
            ],
          ),
        ),
      );
}

class _Tabs extends StatelessWidget {
  const _Tabs({required this.labels, required this.index, required this.onTap});

  final List<String> labels;
  final int index;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: AppColors.cardBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.gold.withValues(alpha: 0.55)),
        ),
        child: Row(children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: GestureDetector(
                onTap: () => onTap(i),
                behavior: HitTestBehavior.opaque,
                child: Container(
                  height: 38,
                  alignment: Alignment.center,
                  decoration: i == index
                      ? BoxDecoration(
                          borderRadius: BorderRadius.circular(11),
                          gradient: const LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0xFFB98330), Color(0xFF6E4B1A)],
                          ),
                          border: Border.all(color: AppColors.goldBright),
                        )
                      : null,
                  child: Text(labels[i],
                      style: TextStyle(
                          color: i == index
                              ? const Color(0xFFFFF3C8)
                              : AppColors.textMuted,
                          fontSize: 14,
                          fontWeight: FontWeight.w700)),
                ),
              ),
            ),
        ]),
      );
}

/// 떠난 정령이 보낸 편지 모아 보기
Future<void> _showLetters(BuildContext context, AppController c) =>
    showGameSheet<void>(
      context: context,
      scroll: false,
      builder: (sheet) => SafeArea(
        child: ConstrainedBox(
          constraints:
              BoxConstraints(maxHeight: MediaQuery.sizeOf(sheet).height * 0.8),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
            children: [
              Text('${c.firstSpiritName}의 편지', style: AppText.title(19)),
              const SizedBox(height: 10),
              for (final l in c.receivedLetters.reversed) ...[
                OrnatePanel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(l.title,
                          style:
                              AppText.title(16, color: AppColors.goldBright)),
                      const SizedBox(height: 6),
                      KText(l.body,
                          style: const TextStyle(
                              color: AppColors.text, height: 1.45)),
                      const SizedBox(height: 6),
                      KText('선물: ${l.giftLabel}',
                          style: const TextStyle(
                              color: AppColors.textMuted, fontSize: 12)),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
              ],
            ],
          ),
        ),
      ),
    );


/// 프로필 「도감」 버튼 — 몬스터 ○ · 펫 ○, 새 칸이 있으면 빨간 점
class _CodexButton extends StatelessWidget {
  const _CodexButton({required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final mons = c.purifiedEver.where((m) => Monsters.codexGroup(m) != null).length;
    final pets = c.petCodexOpen ? c.pets.seen.length : 0;
    return InkWell(
      key: const Key('profileCodex'),
      borderRadius: BorderRadius.circular(14),
      onTap: () => CodexPage.open(context, c),
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 8, 12, 8),
        decoration: BoxDecoration(
          color: const Color(0xFF1F1C40),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFF8A6A2A), width: 1.5),
        ),
        child: Row(children: [
          Stack(clipBehavior: Clip.none, children: [
            Image.asset('assets/images/nav_codex.webp',
                width: 36,
                height: 36,
                errorBuilder: (_, __, ___) => const Icon(Icons.menu_book_rounded, color: AppColors.goldBright, size: 30)),
            if (c.codexHasNew)
              Positioned(
                top: -2,
                right: -2,
                child: Container(
                  key: const Key('profileCodexDot'),
                  width: 11,
                  height: 11,
                  decoration: const BoxDecoration(color: Color(0xFFE5484D), shape: BoxShape.circle),
                ),
              ),
          ]),
          const SizedBox(width: 10),
          Text('도감', style: AppText.title(16, color: AppColors.goldBright)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(c.petCodexOpen ? '몬스터 $mons · 펫 $pets' : '몬스터 $mons',
                key: const Key('profileCodexCount'),
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: AppColors.textMuted, fontSize: 13)),
          ),
          const Icon(Icons.chevron_right_rounded, color: AppColors.gold),
        ]),
      ),
    );
  }
}
