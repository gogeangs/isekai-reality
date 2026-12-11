part of '../bag_tab.dart';

/// 전투 자동 마시기 설정: 전투·설정·가방이 같은 창을 쓴다
Future<void> showAutoUseSheet(BuildContext context, AppController c) =>
    showAutoUseWindow(context,
        hp: c.alchemy.autoHp,
        cure: c.alchemy.autoCure,
        mp: c.jobsOpen ? c.alchemy.autoMp : null,
        onMpChanged: (v) => c.setAutoUse(mpPercent: v),
        onChanged: (hp, cure) => c.setAutoUse(hpPercent: hp, cure: cure));

/// 주머니·길가에서 나온 것 한 줄
String gatherLine(({Map<MaterialId, int> mats, int gold, bool note}) r) => [
      for (final e in r.mats.entries) '${Materials.info(e.key).name} +${e.value}',
      if (r.gold > 0) '금화 +${r.gold}',
      if (r.note) '레시피 쪽지 +1',
    ].join(' · ');

/// 묶음 115 떠돌이 상인 창 (#599 시안): 물건마다 칸 · 큰 그림 · 게임의 금색 값 단추 (금화 그림 + 값) ·
/// 떠나는 시간 주황 띠 · 닫기는 오른쪽 위 ✕ · 내 금화는 목록 바로 위 · 산 물건은 흐리게 「팔렸어요」.
/// 멀리 있으면 고르는 네모 + 「펫 보내서 사기」 · 물건 목록 아래 「상인의 부탁」 칸
Future<void> showMerchantSheet(BuildContext context, AppController c) async {
  await c.ensureMerchantRequest();
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (d) => _MerchantDialog(controller: c),
  );
}

const _mNavy = Color(0xFF262A5E);
const _mCard = Color(0xFF1B1F4D);
const _mCardLine = Color(0xFF3D4480);
const _mOrangeBg = Color(0xFF3A2C18);
const _mOrangeLine = Color(0xFFC98A5A);
const _mOrangeInk = Color(0xFFFFD0A0);

class _MerchantDialog extends StatefulWidget {
  const _MerchantDialog({required this.controller});

  final AppController controller;

  @override
  State<_MerchantDialog> createState() => _MerchantDialogState();
}

class _MerchantDialogState extends State<_MerchantDialog> {
  Timer? _tick;
  bool _left = false;

  /// 멀리 있을 때 고른 물건
  final _picked = <String>{};

  AppController get c => widget.controller;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 10), (_) => _check());
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _check() {
    if (!mounted || _left) return;
    if (!c.merchantHere) {
      _left = true;
      final nav = Navigator.of(context);
      showTopNotice(context, '상인이 떠났어요. 또 만나요!', icon: Icons.storefront_rounded);
      nav.pop();
    } else {
      setState(() {});
    }
  }

  Widget _art(String key, double size) {
    final it = c.merchantItem(key);
    if (it.mat != null) return MaterialIcon(it.mat!, size: size);
    return Image.asset(it.image!,
        width: size,
        height: size,
        errorBuilder: (_, __, ___) => Icon(Icons.card_giftcard_rounded, size: size * 0.8, color: AppColors.goldBright));
  }

  Widget _priceChip(int price) => Row(mainAxisSize: MainAxisSize.min, children: [
        const GameIcon('gold', size: 16, fallback: Icons.paid_rounded),
        const SizedBox(width: 3),
        Text(comma(price), style: AppText.name(size: 15, color: AppColors.goldBright)),
      ]);

  Widget _row(String key, {required bool near}) {
    final it = c.merchantItem(key);
    final price = c.gather.offers[key] ?? 0;
    final going = c.merchantReserved(key);
    final sold = c.merchantSoldKey(key) && !going;
    final picked = _picked.contains(key);
    final special = MerchantRules.isSpecial(key);
    final Widget trail;
    if (going) {
      trail = Text('사러 가는 중', style: AppText.name(size: 13, color: AppColors.goldBright));
    } else if (sold) {
      trail = Text('팔렸어요', style: AppText.name(size: 13, color: AppColors.textMuted));
    } else if (near) {
      final short = price - c.player.gold;
      trail = Column(mainAxisSize: MainAxisSize.min, children: [
        GoldButton(
          key: Key('merchantBuy_$key'),
          label: comma(price),
          height: 44,
          fontSize: 16,
          leading: const GameIcon('gold', size: 18, fallback: Icons.paid_rounded),
          onPressed: short <= 0 ? () => _buy(key) : null,
        ),
        if (short > 0)
          Text('금화 ${comma(short)} 부족', style: AppText.desc(size: 11.5, color: const Color(0xFFFF8A80))),
      ]);
    } else {
      trail = Row(mainAxisSize: MainAxisSize.min, children: [
        _priceChip(price),
        const SizedBox(width: 8),
        Container(
          key: Key('merchantPick_$key'),
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            gradient: picked ? kGoldGradient : null,
            color: picked ? null : _mNavy,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: picked ? const Color(0xFFFFF3C8) : const Color(0xFF5A5F95), width: 1.5),
          ),
          child: picked ? const Icon(Icons.check_rounded, size: 22, color: AppColors.goldInk) : null,
        ),
      ]);
    }
    final card = Container(
      key: Key('merchant_$key'),
      margin: const EdgeInsets.only(top: 7),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: BoxDecoration(
        color: _mCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: picked ? const Color(0xFFFFF3C8) : _mCardLine, width: picked ? 1.5 : 1),
      ),
      child: Row(children: [
        _art(key, 46),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              Flexible(child: Text(it.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.name(size: 14.5))),
              if (special) ...[
                const SizedBox(width: 4),
                Container(
                  key: Key('merchantSpecial_$key'),
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: _mOrangeLine),
                  ),
                  child: Text('특별', style: AppText.badge(size: 10.5, color: _mOrangeInk)),
                ),
              ],
            ]),
            KText(it.line, maxLines: 2, style: AppText.desc(size: 12)),
          ]),
        ),
        const SizedBox(width: 8),
        trail,
      ]),
    );
    final out = Opacity(opacity: sold || going ? 0.55 : 1, child: card);
    if (near || sold || going) return out;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => picked ? _picked.remove(key) : _picked.add(key)),
      child: out,
    );
  }

  Future<void> _buy(String key) async {
    final ok = await c.buyFromMerchant(key);
    if (!mounted) return;
    showTopNotice(context, ok ? '${josa(c.merchantItem(key).name, '을/를')} 샀어요.' : '지금은 살 수 없어요.',
        icon: Icons.storefront_rounded);
  }

  /// 상인의 부탁 칸
  Widget _request(bool near) {
    final m = c.merchantRequest;
    if (m == null) {
      if (!c.merchantRequestDone) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Text('고마워! 다음에 또 부탁할게.',
            key: const Key('merchantRequestThanks'), textAlign: TextAlign.center, style: AppText.body(size: 13)),
      );
    }
    final need = c.gather.requestTarget;
    final have = c.player.materialExact(m);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(2, 12, 2, 0),
        child: Text('상인의 부탁', style: AppText.group(size: 12.5)),
      ),
      Container(
        key: const Key('merchantRequest'),
        margin: const EdgeInsets.only(top: 5),
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
        decoration: BoxDecoration(
          color: const Color(0xFF2C2540),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _mOrangeLine),
        ),
        child: Row(children: [
          MaterialIcon(m, size: 46),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              KText('${Materials.info(m).name} $need개만 구해 줘', style: AppText.name(size: 13.5)),
              Text('가진 것 ${comma(have)} / $need',
                  key: const Key('merchantRequestHave'),
                  style: AppText.desc(size: 12, color: have >= need ? const Color(0xFFC9F5D4) : const Color(0xFFFF8A80))),
            ]),
          ),
          const SizedBox(width: 8),
          if (near)
            GoldButton(
              key: const Key('merchantGive'),
              label: '건네기',
              height: 44,
              fontSize: 15,
              onPressed: c.canGiveMerchantRequest
                  ? () async {
                      final ok = await c.giveMerchantRequest();
                      if (!mounted) return;
                      showTopNotice(context, ok ? '부탁한 재료를 건넸어요!' : '지금은 건넬 수 없어요.', icon: Icons.storefront_rounded);
                    }
                  : null,
            )
          else
            SizedBox(
              width: 86,
              child: Text('가까이 가면\n건넬 수 있어요',
                  key: const Key('merchantGiveFar'), textAlign: TextAlign.center, style: AppText.desc(size: 11.5)),
            ),
        ]),
      ),
    ]);
  }

  Future<void> _sendPet() async {
    final keys = [for (final k in c.gather.offers.keys) if (_picked.contains(k)) k];
    if (keys.isEmpty) return;
    final total = keys.fold<int>(0, (t, k) => t + (c.gather.offers[k] ?? 0));
    final uid = await _pickMerchantPet(context, c, keys, total);
    if (uid == null || !mounted) return;
    final name = c.senderName(uid);
    final mins = (c.planMerchantFetch(uid).time.inSeconds + 59) ~/ 60;
    // 보내기 전에 한 번 물어요: 살 것 · 금화 합 · 걸리는 시간 (보낸 뒤에는 취소 없음)
    final yes = await showDialog<bool>(
      context: context,
      builder: (d) => GameAlert(
        key: const Key('merchantSendConfirm'),
        title: Text('${josa(name, '을/를')} 보낼까요?', style: AppText.dialogTitle(19)),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          KText(keys.map((k) => c.merchantItem(k).name).join(' · '), style: AppText.body()),
          const SizedBox(height: 6),
          Text('금화 ${comma(total)} · 다녀오는 데 $mins분', style: AppText.body()),
          const SizedBox(height: 6),
          Text('보낸 뒤에는 취소할 수 없어요.', style: AppText.desc(size: 12)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('그만두기')),
          TextButton(key: const Key('merchantSendOk'), onPressed: () => Navigator.pop(d, true), child: const Text('보내기')),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    final r = await c.sendMerchantFetch(uid, keys);
    if (!mounted) return;
    if (r == ExpeditionCheck.ok) _picked.clear();
    showTopNotice(context, r == ExpeditionCheck.ok ? '${josa(name, '이/가')} 사러 갔어요' : '지금은 보낼 수 없어요',
        icon: Icons.storefront_rounded);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final g = c.gather;
        final near = c.merchantNear;
        final dist = c.merchantDistanceM;
        final trip = c.merchantFetch;
        _picked.removeWhere((k) => c.merchantSoldKey(k) || c.merchantReserved(k));
        final total = _picked.fold<int>(0, (t, k) => t + (g.offers[k] ?? 0));
        final keys = [
          for (final k in g.offers.keys) if (!MerchantRules.isSpecial(k)) k,
          for (final k in g.offers.keys) if (MerchantRules.isSpecial(k)) k,
        ];
        final distLine = trip != null
            ? '${josa(trip.petName, '이/가')} 사러 가는 중 · ${((trip.returnAt.difference(c.now).inSeconds + 59) ~/ 60).clamp(1, 999)}분'
            : near
                ? '바로 앞이에요 · 바로 살 수 있어요'
                : '여기서 ${dist == null ? '?' : comma(dist.round())}m · 가까이 가면 바로 살 수 있어요';
        final mq = MediaQuery.of(context);
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
          child: Container(
            key: const Key('merchantDialog'),
            constraints: BoxConstraints(maxHeight: mq.size.height - mq.padding.vertical - 48),
            decoration: BoxDecoration(
              color: _mNavy,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppColors.gold, width: 2),
              boxShadow: const [BoxShadow(color: Color(0xCC000000), blurRadius: 30, offset: Offset(0, 12))],
            ),
            child: Stack(children: [
              SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(14, 16, 14, 16),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    Image.asset('assets/images/merchant.webp',
                        width: 66,
                        height: 66,
                        errorBuilder: (_, __, ___) =>
                            const Icon(Icons.storefront_rounded, size: 46, color: AppColors.goldBright)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('떠돌이 상인', style: AppText.dialogTitle(20)),
                        const SizedBox(height: 5),
                        Container(
                          key: const Key('merchantLeft'),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                          decoration: BoxDecoration(
                            color: _mOrangeBg,
                            borderRadius: BorderRadius.circular(99),
                            border: Border.all(color: _mOrangeLine),
                          ),
                          child: Text(c.merchantHere ? '${c.merchantMinutesLeft}분 뒤 떠나요' : '상인이 떠났어요',
                              style: AppText.name(size: 12, color: _mOrangeInk)),
                        ),
                      ]),
                    ),
                    const SizedBox(width: 40),
                  ]),
                  Container(
                    key: const Key('merchantDistance'),
                    margin: const EdgeInsets.only(top: 10),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: _mCard,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                          color: trip != null
                              ? AppColors.gold
                              : near
                                  ? const Color(0xFF3F8F5C)
                                  : _mCardLine),
                    ),
                    child: Text(distLine,
                        textAlign: TextAlign.center,
                        style: AppText.chip(
                            size: 12,
                            color: trip != null
                                ? AppColors.goldBright
                                : near
                                    ? const Color(0xFFC9F5D4)
                                    : AppColors.textMuted)),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 8, right: 2, bottom: 2),
                    child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                      const GameIcon('gold', size: 16, fallback: Icons.paid_rounded),
                      const SizedBox(width: 4),
                      Text(comma(c.player.gold),
                          key: const Key('merchantGold'), style: AppText.name(size: 13, color: AppColors.goldBright)),
                    ]),
                  ),
                  for (final k in keys) _row(k, near: near),
                  _request(near),
                  if (!near && trip == null && keys.any((k) => !c.merchantSoldKey(k))) ...[
                    const SizedBox(height: 12),
                    GoldButton(
                      key: const Key('merchantSendPet'),
                      label: _picked.isEmpty ? '살 것을 골라요' : '펫 보내서 사기 · 금화 ${comma(total)}',
                      height: 52,
                      fontSize: 16,
                      onPressed: _picked.isEmpty || !c.merchantHere ? null : _sendPet,
                    ),
                  ],
                ]),
              ),
              Positioned(
                right: 4,
                top: 4,
                child: IconButton(
                  key: const Key('merchantClose'),
                  iconSize: 22,
                  constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                  icon: const Icon(Icons.close_rounded, color: AppColors.text),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
            ]),
          ),
        );
      },
    );
  }
}

/// 「누구를 보낼까요?」 — 재료 가져오기 심부름과 같은 얼굴 칸 (빨리 다녀오는 순 · 못 가면 흐리게 · 「늦어요」)
Future<String?> _pickMerchantPet(BuildContext context, AppController c, List<String> keys, int total) async {
  unawaited(c.prepareMerchantRoute());
  String? picked;
  return showGameSheet<String>(
    context: context,
    builder: (pick) => ListenableBuilder(
      listenable: c,
      builder: (pick, _) => StatefulBuilder(builder: (pick, setPick) {
        final ids = c.merchantSenders;
        final plans = {for (final id in ids) id: c.planMerchantFetch(id)};
        final sorted = [...ids]..sort((a, b) {
            final pa = plans[a]!, pb = plans[b]!;
            if (pa.ok != pb.ok) return pa.ok ? -1 : 1;
            return pa.time.compareTo(pb.time);
          });
        if (picked != null && !(plans[picked]?.ok ?? false)) picked = null;
        return SafeArea(
          child: Padding(
            key: const Key('merchantPetPicker'),
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('누구를 보낼까요?', style: AppText.dialogTitle(19)),
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: 6, children: [
                InfoChip(keys.map((k) => c.merchantItem(k).name).join(' · ')),
                InfoChip('금화 ${comma(total)} 을 먼저 내요'),
              ]),
              const SizedBox(height: 12),
              FacePickGrid(
                maxHeight: MediaQuery.sizeOf(pick).height * 0.55,
                children: [
                  for (final id in sorted)
                    () {
                      final plan = plans[id]!;
                      final why = switch (plan.check) {
                        ExpeditionCheck.ok =>
                          '${((plan.time.inSeconds + 59) ~/ 60).clamp(1, 9999)}분 · 기력 ${plan.mpCost}',
                        ExpeditionCheck.busy => '원정 중',
                        ExpeditionCheck.tired => '지쳐 쉬는 중',
                        ExpeditionCheck.training => '훈련 중',
                        ExpeditionCheck.notEnoughMp => '기력이 모자라요',
                        ExpeditionCheck.late => '늦어요',
                        ExpeditionCheck.needsLocation => '위치를 찾는 중',
                        _ => '지금은 못 가요',
                      };
                      final pet = id.isEmpty ? null : c.pets.byUid(id);
                      return FacePickCell(
                        key: Key('merchantPet_${id.isEmpty ? 'spirit' : id}'),
                        face: pet == null
                            ? Image.asset(spiritAsset(c.profile.spiritKind),
                                width: 80, height: 80, errorBuilder: (_, __, ___) => const SizedBox(width: 80))
                            : PetArt.of(pet, size: 80),
                        name: c.senderName(id),
                        sub: why,
                        subColor: plan.ok ? null : const Color(0xFFFF8A80),
                        selected: picked == id,
                        enabled: plan.ok,
                        onTap: () => setPick(() => picked = picked == id ? null : id),
                      );
                    }(),
                ],
              ),
              const SizedBox(height: 12),
              SendButton(
                key: const Key('merchantPetGo'),
                label: picked == null ? '펫을 골라요' : '${c.senderName(picked!)} 보내기 · 금화 ${comma(total)}',
                onPressed: picked == null || c.player.gold < total ? null : () => Navigator.of(pick).pop(picked),
              ),
            ]),
          ),
        );
      }),
    ),
  );
}
