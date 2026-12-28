// Run: node sw.test.mjs
// Runs sw.js with a fake network and cache: with a saved copy, Palco must always answer.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const code = readFileSync(new URL('./sw.js', import.meta.url), 'utf8');
const APP = 'https://palco.test/', ESPN = 'https://site.api.espn.com/x';

function worker(net, saved = {}) {
  const on = {};
  const self = { addEventListener: (k, f) => { on[k] = f; }, skipWaiting() {}, clients: {}, registration: {} };
  const caches = { match: async r => saved[r.url]?.clone(), open: async () => ({ put: async (r, res) => { saved[r.url] = res; } }) };
  new Function('self', 'caches', 'fetch', 'location', 'clients', code)(self, caches, x => net(x.url ?? x), { origin: 'https://palco.test' }, {});
  return async (url, mode = 'cors') => {
    let answer;
    on.fetch({ request: { url, mode, method: 'GET' }, respondWith: p => { answer = p; } });
    const t = Date.now(), res = await answer;
    return { text: await res.text(), status: res.status, copy: res.headers.get('x-palco-cache'), ms: Date.now() - t };
  };
}
const old = () => new Response('copia');
const hang = () => new Promise(() => {});

await Promise.all([
  (async () => { // network fine: fresh answer, and it is saved
    const saved = { [ESPN]: old() }, r = await worker(async () => new Response('nuevo'), saved)(ESPN);
    assert.equal(r.text, 'nuevo'); assert.equal(r.copy, null); assert.equal(await saved[ESPN].text(), 'nuevo');
  })(),
  (async () => { // no network, and server down: the copy, marked as such for ESPN
    for (const net of [async () => { throw new TypeError('offline'); }, async () => new Response('x', { status: 503 })]) {
      const r = await worker(net, { [ESPN]: old() })(ESPN);
      assert.equal(r.text, 'copia'); assert.equal(r.copy, '1');
    }
  })(),
  (async () => { // nothing saved: the real error gets through
    await assert.rejects(worker(async () => { throw new TypeError('offline'); })(ESPN), /offline/);
    assert.equal((await worker(async () => new Response('x', { status: 404 }))(ESPN)).status, 404);
  })(),
  (async () => { // hung signal: the page opens from the copy, and its files don't wait again
    const ask = worker(hang, { [APP]: old(), [`${APP}app.js`]: old() });
    const page = await ask(APP, 'navigate'), file = await ask(`${APP}app.js`);
    assert.equal(page.text, 'copia'); assert.ok(page.ms < 4000, `page took ${page.ms} ms`);
    assert.equal(file.text, 'copia'); assert.ok(file.ms < 500, `file took ${file.ms} ms`);
  })(),
  (async () => { // slow but alive, nothing saved: keep waiting for the network
    const r = await worker(() => new Promise(ok => setTimeout(ok, 3200, new Response('lento'))))(APP, 'navigate');
    assert.equal(r.text, 'lento');
  })(),
]);
console.log('sw ok');
