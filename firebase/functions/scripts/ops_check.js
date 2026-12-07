// 운영 점검 (읽기만): 진짜 앱 확인 통과율 · 거래 · 하루 금화 증가를 「합계 · 분포」로만 찍는다.
// 공개 CI 기록에 남으므로 계정 번호 · 이름 · 이메일은 찍지 않는다.
const zlib = require('zlib');
const admin = require('firebase-admin');
const R = require('../src/rules');
const { goldDays, norms, limitOf, bandLabel } = require('../src/econ');
const { DAY_LIMITS, BIG_GOLD } = require('../src/market');

const DAY = 86400000;

function pct(a, p) {
  if (!a.length) return 0;
  const s = [...a].sort((x, y) => x - y);
  return s[Math.min(s.length - 1, Math.floor((s.length - 1) * p))];
}
const dist = (a) => (a.length ? `n=${a.length} 가운데 ${pct(a, 0.5)} · 90% ${pct(a, 0.9)} · 99% ${pct(a, 0.99)} · 가장 큼 ${Math.max(...a)}` : 'n=0');

async function main() {
  if (!admin.apps.length) admin.initializeApp();
  const db = admin.firestore();
  const now = Date.now();

  // 1) 진짜 앱 확인 (최근 14일)
  let ok = 0, bad = 0, missing = 0;
  const per = [];
  for (let i = 0; i < 14; i++) {
    const day = R.dayKey(now - i * DAY);
    const s = await db.doc(`appCheckStats/${day}`).get();
    if (!s.exists) continue;
    const d = s.data();
    ok += d.ok || 0;
    bad += d.bad || 0;
    missing += d.missing || 0;
    per.push(`${day} 통과 ${d.ok || 0} · 실패 ${d.bad || 0} · 없음 ${d.missing || 0}`);
  }
  const all = ok + bad + missing;
  console.log(`## 진짜 앱 확인 (최근 14일): 요청 ${all} · 통과 ${ok} (${all ? ((ok / all) * 100).toFixed(1) : 0}%) · 실패 ${bad} · 토큰 없음 ${missing}`);
  for (const l of per) console.log('  ' + l);

  // 2) 거래: 한 사람 하루 올리기 · 사기 · 금화
  const lists = new Map();
  const buys = new Map();
  const vol = new Map();
  const add = (m, k, n) => m.set(k, (m.get(k) || 0) + n);
  const ms = await db.collection('market').get();
  for (const d of ms.docs) {
    const l = d.data();
    const k = `${l.seller}_${R.dayKey(l.at)}`;
    add(lists, k, 1);
    add(vol, k, Number(l.price || l.start || 0));
  }
  const logs = await db.collection('marketLog').get();
  const prices = [];
  for (const d of logs.docs) {
    const t = d.data();
    prices.push(Number(t.price || 0));
    if (!t.buyer) continue;
    const k = `${t.buyer}_${R.dayKey(t.at)}`;
    add(buys, k, 1);
    add(vol, k, Number(t.price || 0));
  }
  console.log(`## 거래: 올린 물건 ${ms.size} · 거래 기록 ${logs.size}`);
  console.log(`  한 사람 하루 올리기: ${dist([...lists.values()])}`);
  console.log(`  한 사람 하루 사기: ${dist([...buys.values()])}`);
  console.log(`  한 사람 하루 금화(올린 값 + 산 값): ${dist([...vol.values()])}`);
  console.log(`  한 거래 값: ${dist(prices)}`);

  // 3) 하루 금화 증가 (백업의 하루 기록) — 레벨 구간마다
  const users = await db.collection('users').get();
  const band = new Map();
  const rows = [];
  let parsed = 0;
  for (const u of users.docs) {
    const meta = u.data();
    if (!meta.gen) continue;
    try {
      const parts = await db.collection(`users/${u.id}/parts`).get();
      const text = parts.docs
        .filter((p) => String(p.data().gen) === String(meta.gen))
        .sort((a, b) => Number(a.id.split('_')[1]) - Number(b.id.split('_')[1]))
        .map((p) => p.data().data || '')
        .join('');
      const snap = JSON.parse(zlib.gunzipSync(Buffer.from(text, 'base64')).toString('utf8'));
      parsed++;
      const lv = Number(meta.level) || 1;
      const b = Math.min(10, Math.floor((lv - 1) / 5));
      const mine = [];
      for (const g of goldDays(snap, 30)) {
        if (g.gold <= 0) continue;
        if (!band.has(b)) band.set(b, []);
        band.get(b).push(g.gold);
        mine.push(g.gold);
      }
      rows.push({ b, days: mine });
    } catch (e) {
      // 읽지 못한 백업은 건너뜀
    }
  }
  console.log(`## 하루 금화 증가 (백업 ${parsed}/${users.size}명 · 최근 30일)`);
  for (const [b, a] of [...band.entries()].sort((x, y) => x[0] - y[0])) {
    console.log(`  ${bandLabel(b)}: ${dist(a)}`);
  }
  // #542 기준으로 걸리는 사람 (우편 금화를 빼기 전이라 위쪽 값)
  const nm = norms(rows.flatMap((r) => r.days.map((gold) => ({ band: r.b, gold }))));
  let people = 0;
  let days = 0;
  for (const r of rows) {
    const lim = limitOf(nm.bands[r.b].norm);
    const over = r.days.filter((g) => g > lim).length;
    days += over;
    if (over) people++;
  }
  console.log(`## #542 금화 급증 기준(보통 × 3, 최소 3,000)으로 걸리는 사람: ${people}/${rows.length}명 · ${days}일 (우편 금화 빼기 전)`);
  for (const [b, v] of Object.entries(nm.bands)) if (v.n) console.log(`  ${bandLabel(Number(b))}: 보통 ${v.norm} (${v.own ? '그 구간' : '전체'} 값) → 기준 ${limitOf(v.norm)}`);
  console.log(`## #542 거래소 하루 한도: 올리기 ${DAY_LIMITS.lists} · 사기 ${DAY_LIMITS.buys} · 금화 ${DAY_LIMITS.gold} · 큰 거래 ${BIG_GOLD}`);
}

main().then(
  () => process.exit(0),
  (e) => {
    console.error('점검 실패:', e.code || e.message);
    process.exit(1);
  },
);
