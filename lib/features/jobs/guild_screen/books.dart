part of '../guild_screen.dart';

/// 묶음 86 #425 · 묶음 90 #450: 조합 「스킬북」 — 책장(deco_guild_shelf 4단) 위에 책 카드 2열 × 4줄.
/// 산 책은 초록 「배움」 도장 + 버튼 흐리게, 금화가 모자라면 흐리게 + 「금화가 ○○ 더 필요해요」
class _BookList extends StatelessWidget {
  const _BookList({required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    // 묶음 97 #488: 그 막이 열린 보통 책만
    final books = c.shownBooks;
    final rows = (books.length / 2).ceil();
    final pages = c.player.materialCount(MaterialId.oldPage);
    return Column(key: const Key('guildBooks'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const KText('스킬북을 사면 그 스킬을 Lv.1로 배워요. 스킬 포인트로 단계를 올리고, 직업을 바꿔도 남아요.',
          style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
      const SizedBox(height: 6),
      // 묶음 97 #488: 낡은 책장 20장 = 보통 책 한 권
      Row(key: const Key('guildPages'), children: [
        const MaterialIcon(MaterialId.oldPage, size: 26),
        const SizedBox(width: 6),
        Expanded(
          child: KText('낡은 책장 $pages장 · ${JobRules.pagesPerBook}장이면 보통 책 한 권',
              style: const TextStyle(color: AppColors.text, fontSize: 12.5, fontWeight: FontWeight.w700)),
        ),
      ]),
      const SizedBox(height: 8),
      AspectRatio(
        aspectRatio: 600 / 1000 * 4 / math.max(4, rows),
        child: Container(
          key: const Key('guildShelf'),
          padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: const Color(0xFF3D3026),
            image: const DecorationImage(image: AssetImage('assets/images/deco_guild_shelf.webp'), fit: BoxFit.fill),
          ),
          child: Column(children: [
            for (var r = 0; r < rows; r++)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    for (var k = 0; k < 2; k++) ...[
                      if (k > 0) const SizedBox(width: 8),
                      Expanded(
                        child: r * 2 + k < books.length
                            ? _BookCard(c: c, skill: books[r * 2 + k].$1, price: books[r * 2 + k].$2)
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ]),
                ),
              ),
          ]),
        ),
      ),
      // 묶음 97 #488: 희귀 책 (조합에서 팔지 않음 · 조각 10장)
      const SizedBox(height: 14),
      Text('희귀 책', key: const Key('guildRareBooks'), style: AppText.title(16, color: AppColors.goldBright)),
      const SizedBox(height: 2),
      const KText('책마다 조각 10장을 모으면 책으로 만들 수 있어요.',
          style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
      const SizedBox(height: 8),
      for (var r = 0; r < (JobRules.rareBooks.length / 2).ceil(); r++) ...[
        EqualHeightRow(gap: 8, children: [
          for (var k = 0; k < 2; k++)
            r * 2 + k < JobRules.rareBooks.length
                ? RareBookCard(c: c, book: JobRules.rareBooks[r * 2 + k])
                : const SizedBox.shrink(),
        ]),
        const SizedBox(height: 8),
      ],
    ]);
  }
}

/// 묶음 97 #488 · 98 #501: 희귀 책 칸 — 아이콘 · 이름 · 「배움 · ○단계 · 가방에 책 ○권 · 조각 ○ / 10」 · 다 모으면 「책으로 만들기」
class RareBookCard extends StatelessWidget {
  const RareBookCard({super.key, required this.c, required this.book});

  final AppController c;
  final (JobSkill, MaterialId, String) book;

  @override
  Widget build(BuildContext context) {
    final (s, shard, _) = book;
    final info = JobRules.skill(s);
    final has = c.hasBook(s);
    final n = c.player.materialCount(shard);
    // 묶음 98 #501: 조각 10장 → 가방에 책 (배운 뒤에도 또 만들 수 있음 — 읽으면 단계 +1)
    final ready = n >= JobRules.shardsPerBook;
    final lv = has ? c.skillLevel(s) : 0;
    final inBag = c.rareBookCount(s);
    return Container(
      key: Key('rareBook_${s.name}'),
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
      decoration: BoxDecoration(
        color: const Color(0xE61C2140),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
            color: ready
                ? AppColors.goldBright
                : has
                    ? const Color(0xFF7FD6A4)
                    : const Color(0xFF47507E),
            width: ready ? 1.8 : 1.2),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Opacity(
              opacity: has || n > 0 || inBag > 0 ? 1 : 0.55,
              child: switch (JobRules.rareItemOf(s)) {
                final m? => MaterialIcon(m, size: 40),
                null => SkillBookArt(s, size: 40),
              }),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(info.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.text, fontSize: 12.5, fontWeight: FontWeight.w800)),
              const SizedBox(height: 1),
              _BookTag(info.isBattle ? '액티브' : '패시브', active: info.isBattle),
            ]),
          ),
        ]),
        const SizedBox(height: 4),
        KText(info.text, style: const TextStyle(color: AppColors.textMuted, fontSize: 10.5, height: 1.3)),
        const SizedBox(height: 4),
        Row(children: [
          MaterialIcon(shard, size: 20),
          const SizedBox(width: 4),
          Text('조각 ${math.min(n, JobRules.shardsPerBook)} / ${JobRules.shardsPerBook}',
              key: Key('rareBookCount_${s.name}'),
              style: TextStyle(
                  color: ready ? AppColors.goldBright : AppColors.text, fontSize: 12, fontWeight: FontWeight.w800)),
        ]),
        const SizedBox(height: 3),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(
            value: (n / JobRules.shardsPerBook).clamp(0, 1).toDouble(),
            minHeight: 4,
            color: AppColors.goldBright,
            backgroundColor: const Color(0x33FFFFFF),
          ),
        ),
        const SizedBox(height: 3),
        Text(
          '${has ? '배움 · $lv단계' : '아직 안 배움'} · 가방에 책 $inBag권',
          key: Key('rareBookState_${s.name}'),
          style: TextStyle(
              color: has ? const Color(0xFF7FD6A4) : AppColors.textMuted, fontSize: 11, fontWeight: FontWeight.w700),
        ),
        if (ready) ...[
          const SizedBox(height: 6),
          GoldButton(
            key: Key('rareBookMake_${s.name}'),
            label: '책으로 만들기',
            height: 32,
            fontSize: 12.5,
            onPressed: () async {
              final ok = await c.makeRareBook(s);
              if (!context.mounted) return;
              showTopNotice(context, ok ? '희귀 스킬북 「${info.name}」 · 가방에 넣었어요' : '만들 수 없어요',
                  icon: ok ? Icons.menu_book_rounded : Icons.info_outline_rounded);
            },
          ),
        ],
      ]),
    );
  }
}

class _BookCard extends StatelessWidget {
  const _BookCard({required this.c, required this.skill, required this.price});

  final AppController c;
  final JobSkill skill;
  final int price;

  @override
  Widget build(BuildContext context) {
    final s = skill;
    final info = JobRules.skill(s);
    final has = c.hasBook(s);
    final short = price - c.player.gold;
    return Container(
      key: Key('book_${s.name}'),
      padding: const EdgeInsets.fromLTRB(7, 6, 7, 6),
      decoration: BoxDecoration(
        color: const Color(0xE61C2140),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: has ? const Color(0xFF7FD6A4) : const Color(0xFF47507E), width: 1.2),
      ),
      child: Stack(clipBehavior: Clip.none, children: [
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SkillBookArt(s, size: 40),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(info.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: AppColors.text, fontSize: 12.5, fontWeight: FontWeight.w800)),
                const SizedBox(height: 1),
                _BookTag(info.isBattle ? '액티브' : '패시브', active: info.isBattle),
              ]),
            ),
          ]),
          const SizedBox(height: 3),
          Expanded(
            child: KText(info.text,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: AppColors.textMuted, fontSize: 10.5, height: 1.3)),
          ),
          if (!has && short > 0 && c.player.materialCount(MaterialId.oldPage) < JobRules.pagesPerBook)
            Text('금화가 ${comma(short)} 더 필요해요',
                key: Key('bookShort_${s.name}'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: AppColors.danger, fontSize: 10, fontWeight: FontWeight.w700)),
          SizedBox(
            height: 30,
            child: has
                ? Container(
                    key: Key('bookOwned_${s.name}'),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.gold.withValues(alpha: 0.4)),
                    ),
                    child: const Text('배움',
                        style: TextStyle(color: AppColors.textMuted, fontSize: 12.5, fontWeight: FontWeight.w800)),
                  )
                : c.player.materialCount(MaterialId.oldPage) >= JobRules.pagesPerBook
                    // 묶음 97 #488: 책장이 20장이면 책장으로
                    ? GoldButton(
                        key: Key('bookPages_${s.name}'),
                        label: '책장 ${JobRules.pagesPerBook}장',
                        height: 30,
                        fontSize: 12.5,
                        onPressed: () async {
                          final ok = await c.pagesForBook(s);
                          if (!context.mounted) return;
                          showTopNotice(context,
                              ok ? '「${info.name}」${josa(info.name, '을/를').substring(info.name.length)} 배웠어요' : '바꿀 수 없어요',
                              icon: ok ? Icons.menu_book_rounded : Icons.info_outline_rounded);
                        },
                      )
                    : GoldButton(
                    key: Key('bookBuy_${s.name}'),
                    label: '금화 ${comma(price)}',
                    height: 30,
                    fontSize: 12.5,
                    onPressed: short > 0
                        ? null
                        : () async {
                            final ok = await c.buyBook(s);
                            if (!context.mounted) return;
                            showTopNotice(context,
                                ok ? '「${info.name}」${josa(info.name, '을/를').substring(info.name.length)} 배웠어요' : '살 수 없어요',
                                icon: ok ? Icons.menu_book_rounded : Icons.info_outline_rounded);
                          },
                  ),
          ),
        ]),
        if (has)
          Positioned(
            right: -2,
            top: 22,
            child: Transform.rotate(
              angle: -0.2,
              child: Container(
                key: Key('bookStamp_${s.name}'),
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 0),
                decoration: BoxDecoration(
                  color: const Color(0xFF0A2A1C),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: const Color(0xFF7FD6A4), width: 2),
                ),
                child: const Text('배움',
                    style: TextStyle(color: Color(0xFF7FD6A4), fontSize: 12, fontWeight: FontWeight.w900)),
              ),
            ),
          ),
      ]),
    );
  }
}

class _BookTag extends StatelessWidget {
  const _BookTag(this.text, {required this.active});
  final String text;
  final bool active;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
        decoration: BoxDecoration(
          color: active ? const Color(0xFFE3B95A) : const Color(0xFF2E7A62),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(text,
            style: TextStyle(
                color: active ? const Color(0xFF2A1D05) : const Color(0xFFE6FFF3), fontSize: 10.5, fontWeight: FontWeight.w800)),
      );
}
