// #537: 계절 꾸미기는 그 계절(한국 시간 달)에만 들임. 이미 들인 꾸미기는 철이 지나도 그대로
const test = require('node:test');
const assert = require('node:assert');
const { MemDb } = require('../src/memdb');
const { GuildService, G } = require('../src/guild');

test('계절 꾸미기: 겨울(12~2월) 눈사람만 · 철 지난 것은 out_of_season · 들인 것은 그대로', async () => {
  const db = new MemDb();
  // 한국 시간 12월 7일 (UTC 12월 6일 16:00)
  let now = Date.parse('2026-12-06T16:00:00Z');
  const g = new GuildService(db, { now: () => now, rand: () => 0.5 });
  await g.create('a', { name: '계절 길드', me: { name: '하루', level: 30, steps: 0 } });
  assert.deepEqual(G.DECO_SEASONS.winter, [12, 1, 2]);
  await assert.rejects(g.decoAdd('a', { id: 'spring' }), /out_of_season/);
  await assert.rejects(g.decoAdd('a', { id: 'summer' }), /out_of_season/);
  await assert.rejects(g.decoAdd('a', { id: 'autumn' }), /out_of_season/);
  await g.decoAdd('a', { id: 'winter' });
  await g.decoAdd('a', { id: 'fountain' }, '계절 꾸미기가 아니면 늘');
  // 한국 시간 3월 1일 0시 (UTC 2월 28일 15:00) → 봄
  now = Date.parse('2027-02-28T15:00:00Z');
  await g.decoAdd('a', { id: 'spring' });
  const p = await g.decoPlace('a', { slot: 0, id: 'winter' });
  assert.equal(p.hall.slots[0], 'winter', '철이 지나도 들인 눈사람은 놓을 수 있음');
});
