// 경제 살피기 (#542 · #543): 백업의 하루 기록에서 하루 금화 증가를 읽고,
// 레벨 구간의 보통 값과 견줘 크게 넘으면 의심 목록에 올린다 (막지 않음).
// 금화 많은 사람 순위용으로 금화 · 거래 지갑을 econ/{uid} 에 적어 둔다.
const zlib = require('zlib');
const R = require('./rules');

const DAY = 86400000;
/** 보통 값의 몇 배를 넘으면 의심 */
const SURGE_MULT = 3;
/** 이보다 적게 는 날은 보지 않음 (작은 구간의 흔들림) */
const SURGE_FLOOR = 3000;
/** 구간 보통 값을 믿으려면 그 구간의 날 수가 이만큼은 있어야 함 (모자라면 전체 보통 값) */
const MIN_SAMPLES = 8;
/** 하루에 살펴보는 사람 수 상한 (예약 작업 시간) */
const MAX_USERS = 3000;
const KEEP = 56 * DAY;

const bandOf = (level) => Math.min(10, Math.floor((Math.max(1, Number(level) || 1) - 1) / 5));
const bandLabel = (b) => `Lv.${b * 5 + 1}~${b === 10 ? '' : b * 5 + 5}`;

function parseHistory(snap) {
  try {
    const h = snap && snap['history.v1'] ? JSON.parse(snap['history.v1']) : [];
    return Array.isArray(h) ? h : [];
  } catch (e) {
    return [];
  }
}

/** 최근 [days]일의 하루 금화 증가 (번 금화 - 쓴 금화가 아니라 번 금화만) */
function goldDays(snap, days = 7, now = Date.now()) {
  const from = R.dayKey(now - days * DAY);
  const out = [];
  for (const r of parseHistory(snap)) {
    const d = String(r.date || '').slice(0, 10);
    if (!d || d < from) continue;
    out.push({ day: d, gold: Math.max(0, Math.floor(Number((r.gains || {}).gold) || 0)) });
  }
  return out;
}

function median(a) {
  if (!a.length) return 0;
  const s = [...a].sort((x, y) => x - y);
  const m = Math.floor(s.length / 2);
  return s.length % 2 ? s[m] : Math.round((s[m - 1] + s[m]) / 2);
}

/** 구간마다 보통 값 (0 인 날은 빼고 가운데 값) */
function norms(samples) {
  const by = new Map();
  const all = [];
  for (const s of samples) {
    if (s.gold <= 0) continue;
    if (!by.has(s.band)) by.set(s.band, []);
    by.get(s.band).push(s.gold);
    all.push(s.gold);
  }
  const overall = median(all);
  const out = {};
  for (let b = 0; b <= 10; b++) {
    const a = by.get(b) || [];
    out[b] = { norm: a.length >= MIN_SAMPLES ? median(a) : overall, n: a.length, own: a.length >= MIN_SAMPLES };
  }
  return { bands: out, overall };
}

/** 의심 기준: 보통 값 × 3 과 3,000 가운데 큰 값 */
const limitOf = (norm) => Math.max(SURGE_FLOOR, Math.round((Number(norm) || 0) * SURGE_MULT));

async function snapshotOf(db, uid, meta) {
  const parts = await db.collection(`users/${uid}/parts`).get();
  const text = parts.docs
    .filter((p) => String(p.data().gen) === String(meta.gen))
    .sort((a, b) => Number(a.id.split('_')[1]) - Number(b.id.split('_')[1]))
    .map((p) => p.data().data || '')
    .join('');
  return JSON.parse(zlib.gunzipSync(Buffer.from(text, 'base64')).toString('utf8'));
}

class EconService {
  constructor(db, { now = () => Date.now(), suspect = null, countSnapshot = null } = {}) {
    this.db = db;
    this.now = now;
    this.suspect = suspect;
    this.countSnapshot = countSnapshot;
  }

  /** 우편을 앱에 건넬 때 그 안의 금화를 날마다 적어 둠 (받으면 지워지는 우편이라) */
  async noteMail(uid, msgs) {
    if (!uid) return;
    const gold = (msgs || []).reduce((a, m) => a + Math.max(0, Math.floor(Number((m.reward || {}).gold) || 0)), 0);
    if (gold <= 0) return;
    const ref = this.db.doc(`mailGold/${uid}_${R.dayKey(this.now())}`);
    await this.db.runTransaction(async (t) => {
      const s = await t.get(ref);
      const g = s.exists ? Number(s.data().gold || 0) : 0;
      t.set(ref, { uid, gold: g + gold, at: this.now(), expireAt: new Date(this.now() + KEEP) });
    });
  }

  /** 그날 · 전날 서버가 우편으로 건넨 금화 (거래 지갑 꺼내기 · 운영자 보상 등) + 최근 7일 모두에게 보상 — 앱은 우편 금화도 번 금화로 적음 */
  async _mailGold(uid, day) {
    const prev = R.dayKey(Date.parse(day + 'T12:00:00+09:00') - DAY);
    let n = 0;
    for (const d of [day, prev]) {
      const s = await this.db.doc(`mailGold/${uid}_${d}`).get();
      if (s.exists) n += Math.max(0, Number(s.data().gold) || 0);
    }
    const from = Date.parse(day + 'T00:00:00+09:00') - 7 * DAY;
    const to = Date.parse(day + 'T00:00:00+09:00') + DAY;
    const bc = await this.db.collection('broadcasts').where('at', '>=', from).get();
    for (const d of bc.docs) {
      const b = d.data();
      if (b.at < to) n += Math.max(0, Number((b.reward || {}).gold) || 0);
    }
    return n;
  }

  /**
   * 하루 한 번 (새벽 4시): 최근 이틀 안에 백업한 사람의 하루 금화 증가를 읽고
   * 레벨 구간 보통 값 × 3 (최소 3,000)을 넘는 날을 의심 목록에 올림. 금화 순위 자리도 함께 적음
   */
  async sweep() {
    const since = new Date(this.now() - 2 * DAY);
    const q = await this.db.collection('users').where('updatedAt', '>=', since).get();
    const people = [];
    let failed = 0;
    for (const u of q.docs.slice(0, MAX_USERS)) {
      const meta = u.data();
      if (!meta.gen) continue;
      try {
        const snap = await snapshotOf(this.db, u.id, meta);
        const band = bandOf(meta.level);
        const days = goldDays(snap, 7, this.now());
        const have = this.countSnapshot ? this.countSnapshot(snap) : { gold: 0 };
        people.push({ uid: u.id, level: Number(meta.level) || 1, band, days, gold: Math.max(0, Math.floor(have.gold || 0)) });
      } catch (e) {
        failed++;
      }
    }
    const samples = people.flatMap((p) => p.days.map((d) => ({ band: p.band, gold: d.gold })));
    const nm = norms(samples);
    let flagged = 0;
    const today = R.dayKey(this.now());
    const yesterday = R.dayKey(this.now() - DAY);
    for (const p of people) {
      const wallet = (await this.db.doc(`tradeWallet/${p.uid}`).get()).data();
      await this.db.doc(`econ/${p.uid}`).set({
        gold: p.gold,
        wallet: Math.max(0, Number((wallet || {}).gold) || 0),
        total: p.gold + Math.max(0, Number((wallet || {}).gold) || 0),
        level: p.level,
        at: this.now(),
        expireAt: new Date(this.now() + KEEP),
      });
      const limit = limitOf(nm.bands[p.band].norm);
      for (const d of p.days) {
        // 어제 · 오늘만 새로 봄 (그 앞은 지난 예약 작업이 봄)
        if (d.day !== today && d.day !== yesterday) continue;
        if (d.gold <= limit) continue;
        const mail = await this._mailGold(p.uid, d.day);
        const own = d.gold - mail;
        if (own <= limit) continue;
        flagged++;
        if (this.suspect) {
          await this.suspect.hit(p.uid, 'gold', { day: d.day, gold: own, norm: nm.bands[p.band].norm, band: bandLabel(p.band), level: p.level });
        }
      }
    }
    const view = {};
    for (const [b, v] of Object.entries(nm.bands)) view[bandLabel(Number(b))] = { norm: v.norm, days: v.n, own: v.own, limit: limitOf(v.norm) };
    await this.db.doc(`stats/goldNorm`).set({ at: this.now(), bands: view, overall: nm.overall, people: people.length, flagged });
    return { people: people.length, failed, flagged };
  }

  /** 운영자: 금화(휴대폰 + 거래 지갑) 많은 사람 위 50 */
  async top({ limit = 50 } = {}) {
    const q = await this.db.collection('econ').orderBy('total', 'desc').limit(Math.min(100, Number(limit) || 50)).get();
    const out = [];
    for (const d of q.docs) {
      const e = d.data();
      const c = (await this.db.doc(`chatUser/${d.id}`).get()).data() || {};
      const s = (await this.db.doc(`suspects/${d.id}`).get()).data();
      out.push({ uid: d.id, name: c.name || '', level: e.level, gold: e.gold, wallet: e.wallet, total: e.total, at: e.at, suspect: s ? s.total || 0 : 0 });
    }
    const n = (await this.db.doc('stats/goldNorm').get()).data() || null;
    return { items: out, norm: n };
  }
}

module.exports = { EconService, goldDays, norms, limitOf, bandOf, bandLabel, median, SURGE_MULT, SURGE_FLOOR };
