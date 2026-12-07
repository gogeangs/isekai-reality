// 묶음 105: #542 부정 방지 1단계 (거래소 하루 한도 · 큰 거래 · 금화 급증) · #543 운영자 페이지 (숫자판 · 한 사람 우편 · 사람 찾기 · 경제 보기)
const test = require('node:test');
const assert = require('node:assert');
const zlib = require('zlib');
const { MemDb } = require('../src/memdb');
const { MarketService, CAT, DAY_LIMITS, BIG_GOLD, bigOf } = require('../src/market');
const { EconService, goldDays, norms, limitOf, SURGE_FLOOR } = require('../src/econ');
const { OpsService, ServerStats } = require('../src/ops');
const { AdminService } = require('../src/admin');
const { SuspectService } = require('../src/suspect');
const { countSnapshot } = require('../src/market');
const { setDeps, handle, cronDaily } = require('../src/router');
const { adminPage } = require('../src/admin_page');

// 2026-12-07(월) 12:00 KST
const T0 = Date.parse('2026-12-07T03:00:00Z');
const DAY = 86400000;

async function backup(db, uid, { days = [], level = 30, at = T0, mats = {}, wallet = 0 } = {}) {
  const gen = 'g' + Math.random().toString(36).slice(2, 7);
  const hist = days.length
    ? days.map(([date, gold]) => ({ date, gains: { gold, ...mats }, spends: {}, goldPurchases: [], shopPurchases: [], itemsUsed: [], counters: {} }))
    : [{ date: '2026-12-07', gains: { gold: 0, ...mats }, spends: {}, goldPurchases: [], shopPurchases: [], itemsUsed: [], counters: {} }];
  const snap = { 'history.v1': JSON.stringify(hist), 'json.armory': JSON.stringify({ items: [], equipped: {} }), 'json.pets': JSON.stringify({ eggs: [] }) };
  const data = zlib.gzipSync(Buffer.from(JSON.stringify(snap))).toString('base64');
  await db.doc(`users/${uid}/parts/${gen}_0`).set({ gen, data });
  await db.doc(`users/${uid}`).set({ gen, parts: 1, level, updatedAt: new Date(at), devices: ['d_' + uid] });
  await db.doc(`tradeWallet/${uid}`).set({ gold: wallet });
}

function market(db, now = () => T0) {
  const suspect = new SuspectService(db, { now });
  const m = new MarketService(db, { now });
  m.suspect = suspect;
  return { m, suspect };
}

// ───────────── #542 거래소 하루 한도

test('#542 하루 한도 값: 올리기 20 · 사기 30 · 금화 100,000 · 큰 거래 20,000', () => {
  assert.deepEqual(DAY_LIMITS, { lists: 20, buys: 30, gold: 100000 });
  assert.equal(BIG_GOLD, 20000);
});

test('#542 보통 거래는 그대로 되고 하루 기록이 쌓임', async () => {
  const db = new MemDb();
  const { m } = market(db);
  await backup(db, 'sellerA1', { mats: { herb: 10 }, wallet: 500 });
  await backup(db, 'buyerB01', { wallet: 5000 });
  const price = CAT.mats.herb * 3 * 2;
  const r = await m.list('sellerA1', { kind: 'mat', key: 'herb', qty: 3, mode: 'fixed', price });
  await m.buy('buyerB01', { id: r.listing.id });
  const s = (await db.doc('marketDay/sellerA1_2026-12-07').get()).data();
  assert.equal(s.lists, 1);
  assert.equal(s.gold, price);
  const b = (await db.doc('marketDay/buyerB01_2026-12-07').get()).data();
  assert.equal(b.buys, 1);
  assert.equal(b.gold, price);
  assert.ok((await db.doc('marketDay/buyerB01_2026-12-07').get()).data().expireAt instanceof Date);
});

test('#542 올리기 21번째 · 사기 31번째 · 금화 100,000 넘으면 막고 의심 목록(하루 한도)에 적음', async () => {
  const db = new MemDb();
  const { m } = market(db);
  await backup(db, 'sellerA1', { mats: { herb: 10 }, wallet: 500 });
  await backup(db, 'buyerB01', { wallet: 5000 });
  const price = CAT.mats.herb * 2;
  await db.doc('marketDay/sellerA1_2026-12-07').set({ lists: 20, buys: 0, gold: 0 });
  await assert.rejects(m.list('sellerA1', { kind: 'mat', key: 'herb', qty: 1, mode: 'fixed', price }), /day_list/);
  await db.doc('marketDay/sellerA1_2026-12-07').set({ lists: 0, buys: 0, gold: 0 });
  const r = await m.list('sellerA1', { kind: 'mat', key: 'herb', qty: 1, mode: 'fixed', price });
  await db.doc('marketDay/buyerB01_2026-12-07').set({ lists: 0, buys: 30, gold: 0 });
  await assert.rejects(m.buy('buyerB01', { id: r.listing.id }), /day_buy/);
  await db.doc('marketDay/buyerB01_2026-12-07').set({ lists: 0, buys: 0, gold: 100000 - price + 1 });
  await assert.rejects(m.buy('buyerB01', { id: r.listing.id }), /day_gold/);
  const sus = (await db.doc('suspects/buyerB01').get()).data();
  assert.equal(sus.counts.limit, 1, '같은 날은 한 번만 셈');
  assert.equal(sus.last.limit.detail.what, 'day_buy');
  // 다음 날은 다시
  const { m: m2 } = market(db, () => T0 + DAY);
  await backup(db, 'buyerB01', { wallet: 5000, at: T0 + DAY });
  assert.ok((await m2.buy('buyerB01', { id: r.listing.id })).ok);
});

test('#542 경매: 내가 이미 부른 값은 빼고 더 부른 만큼만 금화 한도에 셈', async () => {
  const db = new MemDb();
  const { m } = market(db);
  await backup(db, 'sellerA1', { mats: { herb: 10 }, wallet: 500 });
  await backup(db, 'buyerB01', { wallet: 5000 });
  const start = CAT.mats.herb * 2;
  const r = await m.list('sellerA1', { kind: 'mat', key: 'herb', qty: 1, mode: 'auction', price: start, start });
  await m.bid('buyerB01', { id: r.listing.id, amount: start });
  await m.bid('buyerB01', { id: r.listing.id, amount: start + 10 });
  const b = (await db.doc('marketDay/buyerB01_2026-12-07').get()).data();
  assert.equal(b.buys, 2);
  assert.equal(b.gold, start + 10);
});

test('#542 큰 거래 표시: 금화 20,000 넘게 · 주황 · 보스 세트 높은 값 · 영웅 · 전설 알 · 귀한 재료', () => {
  assert.equal(bigOf({ kind: 'mat', key: 'herb' }, 20000), 'gold');
  assert.equal(bigOf({ kind: 'mat', key: 'herb' }, 19999), null);
  assert.equal(bigOf({ kind: 'equip', equip: { base: 'dagger', grade: 'orange' } }, 100), 'rare');
  assert.equal(bigOf({ kind: 'equip', equip: { base: 'dagger', grade: 'blue' } }, 100), null);
  const boss = Object.entries(CAT.equipValue).find(([, v]) => Number(v) >= 1500)[0];
  assert.equal(bigOf({ kind: 'equip', equip: { base: boss, grade: 'blue' } }, 100), 'rare');
  assert.equal(bigOf({ kind: 'egg', eggGrade: 'legend' }, 100), 'rare');
  assert.equal(bigOf({ kind: 'egg', eggGrade: 'rare' }, 100), null);
  const rareMat = Object.entries(CAT.mats).find(([, v]) => Number(v) >= 1000)[0];
  assert.equal(bigOf({ kind: 'mat', key: rareMat }, 100), 'rare');
});

// ───────────── #542 금화 급증

test('#542 하루 금화: 최근 날만 · 번 금화만', () => {
  const snap = { 'history.v1': JSON.stringify([{ date: '2026-11-01', gains: { gold: 9 } }, { date: '2026-12-06', gains: { gold: 1200 }, spends: { gold: 900 } }, { date: '2026-12-07', gains: {} }]) };
  assert.deepEqual(goldDays(snap, 7, T0), [
    { day: '2026-12-06', gold: 1200 },
    { day: '2026-12-07', gold: 0 },
  ]);
  assert.deepEqual(goldDays({ 'history.v1': 'broken' }, 7, T0), []);
  // 보통 값: 구간에 날이 8일 넘게 있으면 그 구간의 가운데 값, 모자라면 전체 가운데 값
  const n = norms([...Array(8).fill({ band: 6, gold: 2000 }), { band: 1, gold: 100 }, { band: 1, gold: 300 }]);
  assert.equal(n.bands[6].norm, 2000);
  assert.equal(n.bands[6].own, true);
  assert.equal(n.bands[1].own, false);
  assert.equal(n.bands[1].norm, 2000);
  assert.equal(limitOf(2000), 6000);
  assert.equal(limitOf(100), SURGE_FLOOR);
});

test('#542 금화 급증: 보통 값 × 3 넘는 날만 의심 목록 (막지 않음) · 우편으로 받은 금화는 뺌 · 정상은 안 걸림', async () => {
  const db = new MemDb();
  const now = () => T0;
  const suspect = new SuspectService(db, { now });
  const e = new EconService(db, { now, suspect, countSnapshot });
  // Lv.31~35 보통 사람 10명: 하루 1,500~2,400
  for (let i = 0; i < 10; i++) {
    await backup(db, `normal${String(i).padStart(4, '0')}`, { level: 32, days: [['2026-12-05', 1500 + i * 100], ['2026-12-06', 1800], ['2026-12-07', 2000 + i * 40]] });
  }
  // 하루 30,000 (보통의 15배) — 의심
  await backup(db, 'cheater01', { level: 33, days: [['2026-12-06', 30000], ['2026-12-07', 2000]], wallet: 700 });
  // 하루 9,000 이지만 그중 8,000 은 거래 지갑에서 꺼낸 우편 금화 — 안 걸림
  await backup(db, 'trader001', { level: 34, days: [['2026-12-07', 9000]] });
  await e.noteMail('trader001', [{ reward: { gold: 8000 } }, { reward: {} }]);
  const r = await e.sweep();
  assert.equal(r.people, 12);
  assert.equal(r.flagged, 1);
  const s = (await db.doc('suspects/cheater01').get()).data();
  assert.equal(s.counts.gold, 1);
  assert.equal(s.last.gold.detail.gold, 30000);
  assert.equal(s.last.gold.detail.band, 'Lv.31~35');
  assert.ok(!(await db.doc('suspects/trader001').get()).exists);
  for (let i = 0; i < 10; i++) assert.ok(!(await db.doc(`suspects/normal${String(i).padStart(4, '0')}`).get()).exists);
  // 금화 순위
  const top = await e.top({});
  assert.equal(top.items[0].uid, 'cheater01');
  assert.equal(top.items[0].wallet, 700);
  assert.equal(top.items[0].suspect, 1);
  assert.ok(top.norm.bands['Lv.31~35'].norm > 0);
});

// ───────────── #543 숫자판 · 찾기 · 우편

test('#543 숫자판: 가입자 · 오늘 · 이번 주 · 문의 · 신고 · 의심 · 오늘 거래 · 서버 · 예약 작업', async () => {
  const db = new MemDb();
  const now = () => T0;
  const { m } = market(db, now);
  const ops = new OpsService(db, { now, market: m });
  await backup(db, 'aaaaaa01', { at: T0 - 3600000 });
  await backup(db, 'aaaaaa02', { at: T0 - 2 * DAY });
  await backup(db, 'aaaaaa03', { at: T0 - 20 * DAY });
  await db.collection('inquiries').add({ status: 'new', at: T0 });
  await db.collection('inquiries').add({ status: 'answered', at: T0 });
  await db.collection('chatReport').add({ status: 'open', at: T0 });
  await db.doc('suspects/aaaaaa01').set({ total: 1, at: T0 - DAY });
  await db.collection('marketLog').add({ price: 300, at: T0 - 3600000, big: null });
  await db.collection('marketLog').add({ price: 25000, at: T0 - 600000, big: 'gold' });
  await db.collection('marketLog').add({ price: 999, at: T0 - DAY });
  await db.doc('serverStats/2026-12-07').set({ req: 120, err: 2, slow: 3 });
  const daily = await ops.daily();
  assert.equal(daily.users, 3);
  assert.equal(daily.week, 1, '이번 주(월요일부터)');
  await ops.cronResult({ ok: true, errors: [] });
  const d = await ops.dashboard();
  assert.equal(d.users, 3);
  assert.equal(d.today, 1);
  assert.equal(d.inquiries, 1);
  assert.equal(d.reports, 1);
  assert.equal(d.suspects, 1);
  assert.deepEqual(d.market, { trades: 2, gold: 25300, big: 1 });
  assert.deepEqual(d.server[0], { day: '2026-12-07', req: 120, err: 2, slow: 3 });
  assert.equal(d.cron.ok, true);
});

test('#543 서버 숫자: 요청마다 쓰지 않고 1분마다 한 번 더함', async () => {
  const db = new MemDb();
  const st = new ServerStats();
  st.note(200, 30);
  st.note(500, 40);
  st.note(200, 2500);
  await st.flush(db, st.flushedAt + 1000);
  assert.ok(!(await db.doc(`serverStats/${st.day}`).get()).exists, '1분 안에는 안 씀');
  const day = st.day;
  await st.flush(db, st.flushedAt + 61000);
  const s = (await db.doc(`serverStats/${day}`).get()).data();
  assert.deepEqual([s.req, s.err, s.slow], [3, 1, 1]);
});

test('#543 사람 찾기: 이름 앞부분 · 친구 코드 · 길드 코드 · 길드 이름', async () => {
  const db = new MemDb();
  const ops = new OpsService(db, { now: () => T0 });
  await db.doc('chatUser/uidHaru0001').set({ name: '하루', friendCode: 'ABCD2345', level: 31 });
  await db.doc('chatUser/uidHaru0002').set({ name: '하루살이', friendCode: 'ZZZZ2345' });
  await db.doc('chatUser/uidBada0001').set({ name: '바다', friendCode: 'QQQQ2345' });
  await db.doc('friendCode/QQQQ2345').set({ uid: 'uidBada0001' });
  await db.doc('guilds/g1').set({ name: '새벽 길드', code: 'DAWN22', level: 3, members: { uidHaru0001: { role: 'master' }, uidBada0001: { role: 'member' } } });
  await db.doc('guildCodes/DAWN22').set({ gid: 'g1' });
  await db.doc('guildOf/uidHaru0001').set({ gid: 'g1' });
  const a = await ops.find({ q: '하루' });
  assert.deepEqual(a.people.map((p) => p.name).sort(), ['하루', '하루살이']);
  assert.equal(a.people.find((p) => p.name === '하루').guild, '새벽 길드 (DAWN22)');
  const b = await ops.find({ q: 'qqqq2345' });
  assert.equal(b.people[0].uid, 'uidBada0001');
  const c = await ops.find({ q: 'dawn22' });
  assert.equal(c.guilds[0].name, '새벽 길드');
  assert.deepEqual(c.guilds[0].members.map((x) => x.name).sort(), ['바다', '하루']);
  const g = await ops.find({ q: '새벽' });
  assert.equal(g.guilds.length, 1);
  assert.deepEqual(await ops.find({ q: '  ' }), { people: [], guilds: [] });
});

test('#543 한 사람에게 우편: 상한 · 운영 기록 · 없는 계정', async () => {
  const db = new MemDb();
  const a = new AdminService(db, { now: () => T0 });
  await db.doc('users/uidHaru0001').set({ gen: 'g' });
  await a.mail('op@x', { uid: 'uidHaru0001', title: '사과 보상', body: '불편을 드렸어요', reward: { gold: 999999, manaStone: 5, footTicket: 2, recruit: 3000, hack: 9 } });
  const box = (await db.collection('inbox/u_uidHaru0001/msgs').get()).docs.map((d) => d.data());
  assert.equal(box.length, 1);
  assert.equal(box[0].from, '여명의 탑 운영실');
  assert.deepEqual(box[0].reward, { gold: 100000, manaStone: 5, footTicket: 2, recruit: 1000 });
  const log = (await db.collection('adminLog').get()).docs.map((d) => d.data());
  assert.equal(log[0].action, 'mail');
  assert.equal(log[0].target, 'uidHaru0001');
  await assert.rejects(a.mail('op@x', { uid: 'uidNobody01', title: 'x' }), /no_user/);
  await assert.rejects(a.mail('op@x', { uid: 'uidHaru0001', title: ' ' }), /bad_text/);
});

test('#543 시세 흐름: 어제까지는 하루 모음 문서, 오늘은 바로 셈 · 큰 거래 목록', async () => {
  const db = new MemDb();
  let now = T0 - DAY;
  const { m } = market(db, () => now);
  await db.collection('marketLog').add({ kind: 'mat', key: 'herb', name: '약초', qty: 2, price: 40, at: T0 - DAY - 3600000 });
  await db.collection('marketLog').add({ kind: 'mat', key: 'herb', name: '약초', qty: 1, price: 30, at: T0 - DAY });
  await db.collection('marketLog').add({ kind: 'mat', key: 'herb', name: '약초', qty: 1, price: 22, at: T0 - 600000 });
  await db.collection('marketLog').add({ kind: 'egg', key: 'egg', name: '전설의 알', qty: 1, price: 900, at: T0 - 600000, big: 'rare', seller: 's', buyer: 'b' });
  now = T0;
  assert.equal(await m.saveDaily('2026-12-06'), 1);
  const y = (await db.doc('marketDaily/2026-12-06').get()).data();
  assert.deepEqual(y.items.mat_herb, { name: '약초', n: 2, min: 20, max: 30, avg: 25 });
  const t = await m.trend({ days: 7 });
  assert.equal(t.days.length, 7);
  assert.equal(t.days[5].day, '2026-12-06');
  assert.equal(t.days[5].items.mat_herb.avg, 25);
  assert.equal(t.days[6].items.mat_herb.avg, 22);
  const big = await m.bigTrades({ days: 7 });
  assert.equal(big.items.length, 1);
  assert.equal(big.items[0].name, '전설의 알');
});

// ───────────── 길 · 예약 작업 · 페이지

function fakeRes() {
  const r = { statusCode: 200, body: null, headers: {} };
  r.set = (k, v) => (r.headers[k] = v);
  r.status = (c) => ((r.statusCode = c), r);
  r.json = (b) => ((r.body = b), r);
  r.send = (b) => ((r.body = b), r);
  return r;
}

test('#543 운영자 길: 숫자판 · 우편 · 찾기 · 경제는 운영자만', async () => {
  const db = new MemDb();
  const now = () => T0;
  const { m, suspect } = market(db, now);
  const ops = new OpsService(db, { now, market: m });
  const econ = new EconService(db, { now, suspect, countSnapshot });
  setDeps({ db, market: m, suspect, ops, econ, admin: new AdminService(db, { now }), env: { ADMIN_EMAILS: 'op@arca.test' }, verify: async (t) => (t === 'op' ? { uid: 'opUid0001', email: 'op@arca.test' } : { uid: 'userUid01', email: 'u@x' }) });
  const call = async (path, token, body = {}) => {
    const res = fakeRes();
    await handle({ method: 'POST', path, body, headers: { authorization: 'Bearer ' + token } }, res);
    return res;
  };
  for (const p of ['/admin/dashboard', '/admin/mail', '/admin/find', '/admin/econ/top', '/admin/econ/trend', '/admin/econ/big']) {
    assert.equal((await call(p, 'user')).statusCode, 403, p);
  }
  const d = await call('/admin/dashboard', 'op');
  assert.equal(d.statusCode, 200);
  assert.ok(Array.isArray(d.body.server));
  assert.equal((await call('/admin/find', 'op', { q: '없는' })).body.people.length, 0);
  assert.equal((await call('/admin/econ/top', 'op')).statusCode, 200);
  setDeps(null);
});

test('#541 새벽 예약 작업: 하나가 실패해도 나머지는 하고, 실패가 있으면 결과에 남김', async () => {
  const db = new MemDb();
  const now = () => T0;
  const ops = new OpsService(db, { now });
  const done = [];
  const r = await cronDaily({
    db,
    ops,
    account: { sweep: async () => (done.push('account'), { deleted: 0 }) },
    market: { settleDue: async () => { throw new Error('boom'); }, saveDaily: async () => (done.push('prices'), 0) },
    deep: { payLastWeek: async () => (done.push('deep'), null) },
    siege: { settleDue: async () => (done.push('siege'), null) },
    econ: { sweep: async () => (done.push('gold'), { people: 0, flagged: 0 }) },
  });
  assert.equal(r.ok, false);
  assert.deepEqual(r.errors, ['market']);
  assert.deepEqual(done, ['account', 'deep', 'siege', 'prices', 'gold']);
  const c = (await db.doc('stats/cron').get()).data();
  assert.equal(c.ok, false);
  assert.deepEqual(c.errors, ['market']);
});

test('#543 운영 페이지: 숫자판 · 사람 찾기 · 한 사람 우편 · 경제 보기 칸', () => {
  const h = adminPage({ WEB_CONFIG: JSON.stringify({ apiKey: 'k', authDomain: 'd' }) });
  for (const id of ['dtiles', 'fq', 'muid', 'mgo', 'etop', 'etrend', 'ebig', 'esus']) assert.ok(h.includes(`id="${id}"`), id);
  const js = h.split('<script>')[1].split('</script>')[0];
  assert.doesNotThrow(() => new Function(js));
});
