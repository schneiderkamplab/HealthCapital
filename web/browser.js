// One encrypted snapshot per browser profile. Compare revisions in the same
// transaction as the write so a stale tab cannot replace another tab's work.
window.healthVault = class {
  #db;
  #revision;
  async read() {
    this.#db ??= await new Promise((resolve, reject) => {
      const open = indexedDB.open('dk.sdu.healthcapital.v1', 1);
      open.onupgradeneeded = () => open.result.createObjectStore('vault');
      open.onsuccess = () => resolve(open.result);
      open.onerror = () => reject(open.error);
      open.onblocked = () => reject(new Error('Storage blocked'));
    });
    this.#revision = undefined;
    const record = await new Promise((resolve, reject) => {
      const r = this.#db.transaction('vault').objectStore('vault').get('current');
      r.onsuccess = () => resolve(r.result);
      r.onerror = () => reject(r.error);
    });
    if (!record) {
      this.#revision = null;
      return '[]';
    }
    const bytes = await crypto.subtle.decrypt(
      {name: 'AES-GCM', iv: record.iv}, record.key, record.ciphertext);
    const json = new TextDecoder().decode(bytes);
    if (!Array.isArray(JSON.parse(json))) throw new Error('Invalid snapshot');
    this.#revision = record.revision;
    return json;
  }
  async write(json) {
    if (this.#revision === undefined) throw new Error('Read storage first');
    const revision = crypto.randomUUID();
    const key = await crypto.subtle.generateKey(
      {name: 'AES-GCM', length: 256}, false, ['encrypt', 'decrypt']);
    const iv = crypto.getRandomValues(new Uint8Array(12));
    const ciphertext = await crypto.subtle.encrypt(
      {name: 'AES-GCM', iv}, key, new TextEncoder().encode(json));
    await new Promise((resolve, reject) => {
      const tx = this.#db.transaction('vault', 'readwrite');
      tx.oncomplete = resolve;
      tx.onabort = () => reject(new Error('Storage changed or unavailable'));
      const store = tx.objectStore('vault');
      const read = store.get('current');
      read.onsuccess = () => {
        if ((read.result?.revision ?? null) !== this.#revision) {
          tx.abort();
          return;
        }
        store.put({revision, key, iv, ciphertext}, 'current');
      };
    });
    this.#revision = revision;
  }
};
