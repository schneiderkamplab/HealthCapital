// Run against a local copy of the exact Pages artifact, including its base path.
import assert from 'node:assert/strict';
import {chromium} from 'playwright-core';

const target = new URL(process.argv[2]);
assert.equal(target.hostname, '127.0.0.1');
const browser = await chromium.launch({channel: 'chrome'});
try {
  const page = await browser.newPage({viewport: {width: 1360, height: 920}});
  const failures = [];
  page.on('pageerror', e => failures.push(e.name));
  page.on('response', r => { if (!r.ok()) failures.push(r.status()); });
  await page.route('**/*', route => {
    if (new URL(route.request().url()).origin === target.origin) return route.continue();
    failures.push('Unexpected external request');
    return route.abort();
  });
  const enable = async () => {
    await page.locator('flt-semantics-placeholder').evaluate(e => e.click());
    await page.getByRole('button',{name:'Archive'}).waitFor();
  };
  await page.goto(target.href);
  await enable();
  await page.getByRole('button', {name:'Start questionnaire'}).click();
  await page.getByRole('radio',{name:'Male',exact:true}).first().click();
  await page.waitForFunction(async () => (await new window.healthVault().read()).includes('"answers"'));
  await page.reload();
  await enable();
  await page.getByRole('button', {name:'Resume questionnaire'}).waitFor();
  const saved = await page.evaluate(async () => {
    const first = new window.healthVault();
    const stale = new window.healthVault();
    const data = await first.read();
    await stale.read();
    await first.write(data);
    let rejected = false;
    try { await stale.write('[]'); } catch { rejected = true; }
    const record = await new Promise((resolve, reject) => {
      const open = indexedDB.open('dk.sdu.healthcapital.v1');
      open.onsuccess = () => {
        const get = open.result.transaction('vault').objectStore('vault').get('current');
        get.onsuccess = () => resolve(get.result);
        get.onerror = reject;
      };
      open.onerror = reject;
    });
    return {rejected, encrypted:record.ciphertext instanceof ArrayBuffer,
      extractable:record.key.extractable, preserved:(await first.read()) === data};
  });
  assert.deepEqual(saved, {rejected:true, encrypted:true, extractable:false, preserved:true});
  assert.deepEqual(failures, []);
  console.log('Passed release app, questionnaire, reload, encrypted storage and stale-tab checks.');
} finally {
  await browser.close();
}
