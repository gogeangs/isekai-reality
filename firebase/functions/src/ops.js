// 운영자 페이지 숫자판 · 사람 찾기 · 서버 상태 (#543)
// 읽기 비용: 무거운 숫자(가입자 · 이번 주)는 새벽 예약 작업이 stats/daily 에 하루 한 번 적고,
// 화면을 열 때는 개수 세기(1,000개당 읽기 1번)와 오늘 것만 바로 센다.
const R = require('./rules');

const DAY = 86400000;
const SLOW_MS = 2000;
const FLUSH_MS = 60000;

const dayStart = (ms) => Date.parse(R.dayKey(ms) + 'T00:00:00+09:00');
const weekStart = (ms) => Date.parse(R.weekKey(ms) + 'T00:00:00+09:00');

async function count(q) {
  try {
    const s = await q.count().get();
    return s.data().count;
  } catch (e) {
    return null;
  }
}

/** 요청 수 · 오류 · 느린 요청: 서버 안에서 모았다가 1분마다 한 번 적음 (요청마다 쓰지 않음) */
class ServerStats {
  constructor() {
    this.reset(Date.now());
    this.flushedAt = Date.now();
  }
  reset(now) {
    this.day = R.dayKey(now);
    this.req = 0;
    this.err = 0;
    this.slow = 0;
  }
  note(status, ms) {
    this.req++;
    if (status >= 500) this.err++;
    if (ms >= SLOW_MS) this.slow++;
  }
  async flush(db, now = Date.now(), force = false) {
    if (!db || (!force && now - this.flushedAt < FLUSH_MS) || !this.req) return;
    const add = { req: this.req, err: this.err, slow: this.slow };
    const day = this.day;
    this.reset(now);
    this.flushedAt = now;
    const ref = db.doc(`serverStats/${day}`);
    try {
      await db.runTransaction(async (t) => {
        const s = await t.get(ref);
        const d = s.exists ? s.data() : { req: 0, err: 0, slow: 0 };
        t.set(ref, { req: d.req + add.req, err: d.err + add.err, slow: d.slow + add.slow, at: now, expireAt: new Date(now + 60 * DAY) });
      });
    } catch (e) {
      // 숫자판용이라 못 적어도 이어서
    }
  }
}

class OpsService {
  constructor(db, { now = () => Date.now(), market = null } = {}) {
    this.db = db;
    this.now = now;
    this.market = market;
  }

  /** 새벽 예약 작업: 무거운 숫자를 하루 한 번 */
  async daily() {
    const now = this.now();
    const d = {
      day: R.dayKey(now),
      users: await count(this.db.collection('users')),
      week: await count(this.db.collection('users').where('updatedAt', '>=', new Date(weekStart(now)))),
      suspects: await count(this.db.collection('suspects')),
      at: now,
    };
    await this.db.doc('stats/daily').set(d);
    return d;
  }

  async cronResult(r) {
    await this.db.doc('stats/cron').set({ ...r, at: this.now() });
  }

  /** 첫 화면 숫자판 */
  async dashboard() {
    const now = this.now();
    const daily = (await this.db.doc('stats/daily').get()).data() || null;
    const cron = (await this.db.doc('stats/cron').get()).data() || null;
    const server = [];
    for (let i = 0; i < 7; i++) {
      const day = R.dayKey(now - i * DAY);
      const s = await this.db.doc(`serverStats/${day}`).get();
      server.push({ day, ...(s.exists ? { req: s.data().req || 0, err: s.data().err || 0, slow: s.data().slow || 0 } : { req: 0, err: 0, slow: 0 }) });
    }
    return {
      users: daily ? daily.users : null,
      week: daily ? daily.week : null,
      dailyAt: daily ? daily.at : null,
      today: await count(this.db.collection('users').where('updatedAt', '>=', new Date(dayStart(now)))),
      inquiries: await count(this.db.collection('inquiries').where('status', '==', 'new')),
      reports: await count(this.db.collection('chatReport').where('status', '==', 'open')),
      suspects: await count(this.db.collection('suspects').where('at', '>=', now - 7 * DAY)),
      market: this.market ? await this.market.today() : null,
      server,
      cron,
      slowMs: SLOW_MS,
    };
  }

  async _person(uid) {
    const c = (await this.db.doc(`chatUser/${uid}`).get()).data() || {};
    const u = (await this.db.doc(`users/${uid}`).get()).data() || null;
    const go = (await this.db.doc(`guildOf/${uid}`).get()).data();
    const g = go ? (await this.db.doc(`guilds/${go.gid}`).get()).data() : null;
    return { uid, name: c.name || '', level: (u && u.level) || c.level || null, friendCode: c.friendCode || '', guild: g ? `${g.name} (${g.code || ''})` : '', backup: !!u };
  }

  /** 사람 찾기: 친구 코드 · 길드 코드 · 이름(앞부분) · 길드 이름(앞부분) · 계정 번호 */
  async find({ q } = {}) {
    const text = String(q || '').trim().slice(0, 40);
    if (!text) return { people: [], guilds: [] };
    const people = new Map();
    const guilds = new Map();
    const code = text.toUpperCase().replace(/[^A-Z0-9]/g, '');
    if (code && code.length <= 12) {
      const f = await this.db.doc(`friendCode/${code}`).get();
      if (f.exists && f.data().uid) people.set(f.data().uid, null);
      const gc = await this.db.doc(`guildCodes/${code}`).get();
      if (gc.exists && gc.data().gid) guilds.set(gc.data().gid, null);
    }
    if (/^[A-Za-z0-9]{20,128}$/.test(text) && (await this.db.doc(`users/${text}`).get()).exists) people.set(text, null);
    const byName = await this.db.collection('chatUser').where('name', '>=', text).where('name', '<', text + '').limit(20).get();
    for (const d of byName.docs) people.set(d.id, null);
    const gByName = await this.db.collection('guilds').where('name', '>=', text).where('name', '<', text + '').limit(10).get();
    for (const d of gByName.docs) guilds.set(d.id, null);
    const outG = [];
    for (const gid of guilds.keys()) {
      const g = (await this.db.doc(`guilds/${gid}`).get()).data();
      if (!g) continue;
      const members = [];
      for (const m of Object.keys(g.members || {}).slice(0, 50)) {
        const c = (await this.db.doc(`chatUser/${m}`).get()).data() || {};
        members.push({ uid: m, name: c.name || '' });
      }
      outG.push({ gid, name: g.name, code: g.code || '', level: g.level || 1, members });
    }
    const outP = [];
    for (const uid of [...people.keys()].slice(0, 30)) outP.push(await this._person(uid));
    return { people: outP, guilds: outG };
  }
}

module.exports = { OpsService, ServerStats, SLOW_MS };
