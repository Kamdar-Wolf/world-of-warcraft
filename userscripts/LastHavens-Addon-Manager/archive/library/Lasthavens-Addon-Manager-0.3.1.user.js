// ==UserScript==
// @name         Lasthavens Addon Manager – Android
// @namespace    lasthavens-addon-manager-userscript
// @version      0.3.1
// @description  Import vlastních addonů pro webový klient Lasthavens 3.3.5a.
// @match        https://lasthavens.com/play*
// @run-at       document-start
// @sandbox      raw
// @grant        GM_getValue
// @grant        GM_registerMenuCommand
// @grant        unsafeWindow
// @noframes
// @license      MIT
// ==/UserScript==

// Adaptace projektu https://github.com/Jamba777/lasthavens-addon-manager (76c0e0e)
/*
MIT License

Copyright (c) 2026 Lasthavens Addon Manager contributors

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.

MIT License

Copyright (c) 2026 Arjun Barrett

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
*/
(() => {
"use strict";
if (!["/play", "/play/"].includes(location.pathname)) return;
const MiB = 1024 * 1024;
const maxArchiveBytes = 512 * MiB;
const maxDirectoryBytes = 16 * MiB;
const maxExpandedBytes = 1536 * MiB;
const maxTocBytes = MiB;
const decoder = new TextDecoder();
const validFolder = /^[A-Za-z0-9_-]+$/;

class AddonError extends Error {
  constructor(code, detail = "") {
    super(code);
    this.code = code;
    this.detail = detail;
  }
}

function safePath(name) {
  const path = name.replaceAll("\\", "/");
  const parts = path.replace(/\/$/, "").split("/");
  if (/[\x00-\x1f:]/.test(path) || parts.some((part) => !part || part === "." || part === "..")) {
    throw new AddonError("path", name);
  }
  return path;
}

const crcTable = Uint32Array.from({ length: 256 }, (_, value) => {
  for (let bit = 0; bit < 8; bit++) {
    value = (value >>> 1) ^ ((value & 1) ? 0xedb88320 : 0);
  }
  return value;
});
async function readZipSlice(file, at, size) {
  if (at < 0 || size < 0 || at + size > file.size) throw new AddonError("zip");
  return new DataView(await file.slice(at, at + size).arrayBuffer());
}

async function inspectZip(file) {
  if (file.size > maxArchiveBytes) throw new Error("ZIP překračuje 512 MiB.");
  const length = Math.min(file.size, 65557);
  const tail = await readZipSlice(file, file.size - length, length);
  let e = length - 22;
  for (; e >= 0; e--) {
    if (tail.getUint32(e, true) === 0x06054b50 &&
        e + 22 + tail.getUint16(e + 20, true) === length) break;
  }
  if (e < 0) throw new AddonError("zip");
  const count = tail.getUint16(e + 10, true);
  const start = tail.getUint32(e + 16, true);
  const size = tail.getUint32(e + 12, true);
  if (tail.getUint16(e + 4, true) || tail.getUint16(e + 6, true) ||
      tail.getUint16(e + 8, true) !== count || count === 0xffff ||
      start === 0xffffffff || size === 0xffffffff) {
    throw new AddonError("unsupported");
  }
  if (start + size > file.size - length + e || size > maxDirectoryBytes) {
    throw new AddonError("zip");
  }
  const v = await readZipSlice(file, start, size);
  const bytes = new Uint8Array(v.buffer);
  const entries = new Map();
  const seen = new Set();
  let at = 0;
  for (let i = 0; i < count; i++) {
    if (at + 46 > size || v.getUint32(at, true) !== 0x02014b50) {
      throw new AddonError("zip");
    }
    const nameSize = v.getUint16(at + 28, true);
    const next = at + 46 + nameSize + v.getUint16(at + 30, true) + v.getUint16(at + 32, true);
    if (!nameSize || next > size) throw new AddonError("zip");
    const name = decoder.decode(bytes.subarray(at + 46, at + 46 + nameSize));
    const path = safePath(name);
    const lower = path.toLowerCase();
    if (seen.has(lower)) throw new AddonError("duplicate", path);
    seen.add(lower);
    if (!path.endsWith("/") && !lower.startsWith("__macosx/") &&
        !/(^|\/)\.(git|svn)(\/|$)/i.test(path)) {
      entries.set(path, {
        name,
        size: v.getUint32(at + 24, true),
        compressed: v.getUint32(at + 20, true),
        crc: v.getUint32(at + 16, true),
        offset: v.getUint32(at + 42, true),
        flags: v.getUint16(at + 8, true),
        method: v.getUint16(at + 10, true),
        disk: v.getUint16(at + 34, true),
        mode: v.getUint32(at + 38, true) >>> 16,
      });
    }
    at = next;
  }
  if (at !== size) throw new AddonError("zip");
  return { entries, start };
}

async function extractEntry(file, entry, start) {
  if ((entry.flags & 1) || entry.disk || ![0, 8].includes(entry.method) ||
      (entry.mode & 0xf000) === 0xa000 || entry.offset === 0xffffffff ||
      entry.compressed === 0xffffffff || entry.size === 0xffffffff) {
    throw new AddonError("unsupported", entry.name);
  }
  if (entry.offset + 30 > start) throw new AddonError("zip", entry.name);
  const header = await readZipSlice(file, entry.offset, 30);
  if (header.getUint32(0, true) !== 0x04034b50 ||
      header.getUint16(6, true) !== entry.flags ||
      header.getUint16(8, true) !== entry.method) {
    throw new AddonError("zip", entry.name);
  }
  const nameLength = header.getUint16(26, true);
  const nameAt = entry.offset + 30;
  const dataAt = nameAt + nameLength + header.getUint16(28, true);
  if (dataAt + entry.compressed > start ||
      (entry.method === 0 && entry.compressed !== entry.size)) {
    throw new AddonError("zip", entry.name);
  }
  if (decoder.decode(await readZipSlice(file, nameAt, nameLength)) !== entry.name) {
    throw new AddonError("zip", entry.name);
  }
  const blob = file.slice(dataAt, dataAt + entry.compressed);
  let stream = blob.stream();
  let size = 0;
  let crc = 0xffffffff;
  if (entry.method === 8) stream = stream.pipeThrough(new DecompressionStream("deflate-raw"));
  const verifier = new TransformStream({
    transform(chunk, controller) {
      size += chunk.length;
      if (size > entry.size) throw new AddonError("integrity", entry.name);
      for (const byte of chunk) crc = (crc >>> 8) ^ crcTable[(crc ^ byte) & 255];
      if (entry.method === 8) controller.enqueue(chunk);
    },
    flush() {
      if (size !== entry.size || ((crc ^ 0xffffffff) >>> 0) !== entry.crc) {
        throw new AddonError("integrity", entry.name);
      }
    },
  });
  const result = await new realm.Response(stream.pipeThrough(verifier)).blob();
  return entry.method === 0 ? blob : result;
}

function cleanTocText(text = "") {
  return text.replace(/\|T[^|]*\|t|\|A[^|]*\|a|\|c[0-9a-f]{8}|\|r/gi, "").trim();
}

function tocMeta(text) {
  const m = Object.create(null);
  for (const line of text.split(/\r?\n/)) {
    const field = line.trimStart().match(/^##\s*([^:]+):\s*(.*)$/);
    if (field) m[field[1].trim().toLowerCase()] = field[2].trim();
  }
  return {
    title: cleanTocText(m.title),
    version: cleanTocText(m.version),
    interface: m.interface || "",
    dependencies: (m.dependencies || m.requireddeps || m.deps || "").split(/[,\s]+/).filter(Boolean),
  };
}

function interfaceVersions(addon) {
  return (addon.interface || "").match(/\b\d{4,6}\b/g)?.map(Number) || [];
}

function differentClient(addon) {
  if (addon.forever) return true;
  const versions = interfaceVersions(addon);
  return versions.length > 0 && versions.every((version) =>
    version >= 40000 || (version >= 16000 && version < 17000));
}

function findAddonRoots(entries) {
  const tocsByDir = new Map();
  for (const [path, entry] of entries) {
    if (!/\.toc$/i.test(path)) continue;
    const slash = path.lastIndexOf("/");
    const dir = slash < 0 ? "" : path.slice(0, slash);
    const filename = path.slice(slash + 1);
    const stem = filename.slice(0, -4);
    const flavor = stem.match(/[-_](forever|vanilla|classic|mainline|retail|bcc|tbc|wrath|wotlk|cata|mists|mop)$/i);
    const name = flavor ? stem.slice(0, flavor.index) : stem;
    if (!validFolder.test(name)) continue;
    if (!tocsByDir.has(dir)) tocsByDir.set(dir, []);
    tocsByDir.get(dir).push({ path, entry, name, filename, flavor: flavor?.[1].toLowerCase() });
  }
  const roots = [];
  for (const [dir, tocs] of tocsByDir) {
    const folder = dir.split("/").pop() || "";
    const exact = tocs.filter((toc) => toc.name.toLowerCase() === folder.toLowerCase() ||
      toc.filename.toLowerCase() === folder.toLowerCase() + ".toc");
    const chosen = exact.length ? exact : tocs;
    if (new Set(chosen.map((toc) => toc.name.toLowerCase())).size !== 1) continue;
    if (dir && !exact.length &&
        !folder.toLowerCase().startsWith(chosen[0].name.toLowerCase() + "-")) continue;
    roots.push({ dir, folder: chosen[0].name, tocs: chosen });
  }
  return roots.filter((root) => !roots.some((other) =>
    other !== root && (!other.dir || root.dir.startsWith(other.dir + "/"))));
}

async function importZip(file, progress) {
  const { entries, start } = await inspectZip(file);
  const roots = findAddonRoots(entries);
  if (!roots.length) throw new AddonError("toc");
  const groups = [];
  const seen = new Set();
  for (const root of roots) {
    const id = root.folder.toLowerCase();
    if (id.startsWith("blizzard_") || seen.has(id)) throw new AddonError("folder", root.folder);
    seen.add(id);
    const prefix = root.dir ? root.dir + "/" : "";
    const selected = [...entries].filter(([path]) => path.startsWith(prefix));
    const size = selected.reduce((sum, [, entry]) => sum + entry.size, 0);
    groups.push({ ...root, id, prefix, selected, size });
  }
  const total = groups.reduce((sum, group) => sum + group.size, 0);
  if (total > maxExpandedBytes) throw new Error("Rozbalené složky addonů překračují 1,5 GiB.");
  const results = [];
  let done = 0;
  let lastUpdate = 0;
  for (const group of groups) {
    const tocs = [];
    const files = Object.create(null);
    const manifests = new Map(group.tocs.map((toc) => [toc.path, toc]));
    for (const [path, entry] of group.selected) {
      const toc = manifests.get(path);
      if (toc && entry.size > maxTocBytes) throw new AddonError("toc", path);
      const data = await extractEntry(file, entry, start);
      files[path.slice(group.prefix.length)] = data;
      if (toc) tocs.push({ ...toc, info: tocMeta(await data.text()) });
      done += entry.size;
      if (performance.now() - lastUpdate > 200) {
        progress(Math.floor((done / (total || 1)) * 100));
        lastUpdate = performance.now();
      }
    }
    const canonicalName = group.folder + ".toc";
    const canonical = tocs.find((toc) => toc.filename.toLowerCase() === canonicalName.toLowerCase());
    const wrath = tocs.find((toc) => interfaceVersions(toc.info).includes(30300));
    const picked = wrath || canonical || tocs[0];
    if (wrath && wrath !== canonical) {
      files[canonical?.filename || canonicalName] = files[wrath.filename];
    }
    results.push({
      ...picked.info,
      id: group.id,
      folder: group.folder,
      title: picked.info.title || group.folder,
      forever: !wrath && (picked.flavor === "forever" || /[-_]forever\.zip$/i.test(file.name)),
      requiresCanonicalToc: !canonical && !wrath,
      enabled: false,
      size: group.size,
      source: file.name,
      files,
    });
  }
  return results;
}
const legacyKey = "lasthavens-addons";
const databaseName = "lasthavens-addon-manager";
const addonsStore = "addons";
const settingsStore = "settings";

function openDatabase() {
  return new Promise((resolve, reject) => {
    const request = indexedDB.open(databaseName, 1);
    request.onupgradeneeded = () => {
      request.result.createObjectStore(addonsStore, { keyPath: "id" });
      request.result.createObjectStore(settingsStore);
    };
    request.onerror = () => reject(request.error);
    request.onblocked = () => reject(new Error("Úložiště blokuje jiná karta LastHavens. Zavři ji a obnov hru."));
    request.onsuccess = () => {
      const database = request.result;
      database.onversionchange = () => database.close();
      resolve(database);
    };
  });
}

// A successful request alone does not guarantee that the transaction was committed.
function transaction(database, stores, mode, action) {
  return new Promise((resolve, reject) => {
    const tx = database.transaction(stores, mode);
    let operationError;
    let result;
    tx.oncomplete = () => resolve(result);
    tx.onabort = () => reject(operationError || tx.error || new Error("Zápis do úložiště byl přerušen."));
    function run(callback) {
      try {
        callback();
      } catch (error) {
        operationError = error;
        tx.abort();
      }
    }
    const onResult = (request, handler) => {
      request.onsuccess = () => run(() => handler(request.result));
    };
    run(() => action(tx, onResult, (value) => { result = value; }));
  });
}

async function openLibrary() {
  const database = await openDatabase();
  await transaction(database, [addonsStore, settingsStore], "readwrite", (tx, onResult) => {
    const settings = tx.objectStore(settingsStore);
    onResult(settings.get(legacyKey), (migrated) => {
      if (migrated) return;
      const previous = GM_getValue(legacyKey, { addons: [] });
      if (!Array.isArray(previous.addons)) throw new Error("Starší seznam addonů nelze načíst.");
      const store = tx.objectStore(addonsStore);
      for (const addon of previous.addons) {
        if (!validFolder.test(addon.folder)) continue;
        const id = addon.folder.toLowerCase();
        const files = Object.fromEntries(Object.entries(addon.files).map(([path, value]) => {
          const decoded = typeof Uint8Array.fromBase64 === "function"
            ? Uint8Array.fromBase64(value)
            : Uint8Array.from(atob(value), (char) => char.charCodeAt(0));
          return [path, new Blob([decoded])];
        }));
        store.put({ ...addon, id, files });
      }
      settings.put(true, legacyKey);
    });
  });
  return database;
}

function readAddons(database) {
  return transaction(database, addonsStore, "readonly", (tx, onResult, setResult) => {
    onResult(tx.objectStore(addonsStore).getAll(), setResult);
  });
}

function saveImported(database, items) {
  return transaction(database, addonsStore, "readwrite", (tx, onResult) => {
    const store = tx.objectStore(addonsStore);
    for (const addon of items) {
      onResult(store.get(addon.id), (old) => {
        addon.enabled = !!old?.enabled && !loadBlocked(addon);
        store.put(addon);
      });
    }
  });
}

function setEnabled(database, id, enabled) {
  return transaction(database, addonsStore, "readwrite", (tx, onResult) => {
    const store = tx.objectStore(addonsStore);
    onResult(store.get(id), (addon) => {
      if (!addon) return;
      if (enabled && loadBlocked(addon)) throw new Error(loadBlocked(addon));
      store.put({ ...addon, enabled });
    });
  });
}

function removeAddon(database, id) {
  return transaction(database, addonsStore, "readwrite", (tx) => tx.objectStore(addonsStore).delete(id));
}

function loadBlocked(addon) {
  if (differentClient(addon)) return "Tento balík je pro jinou verzi WoW.";
  if (addon.requiresCanonicalToc) return "Chybí .toc pro WoW 3.3.5a.";
  return "";
}

// Runs both on the page and in game workers. All addon bytes stay local.
const LHInstallOverlay = function (files, base, realm = globalThis) {
  const Native = realm.XMLHttpRequest,
    paths = Object.keys(files);
  const entries = paths.map((p) => files[p].size + "\t" + p).join("\n");
  const origin = new URL(base).origin;
  const findBlock = (path) => {
    const match = path.match(/^\/blocks\/(.+)\/\d+-(\d+)-(\d+)k\.bin$/);
    if (!match) return null;
    let name;
    try {
      name = decodeURIComponent(match[1]);
    } catch {
      return null;
    }
    if (!Object.hasOwn(files, name)) return null;
    const length = Number(match[3]) * 1024;
    return { file: files[name], start: Number(match[2]) * length, length };
  };
  if (typeof realm.document !== "undefined" && paths.length) {
    // The page also prefetches WebVFS blocks using fetch, outside the worker.
    const nativeFetch = realm.fetch.bind(realm);
    realm.fetch = async (input, options) => {
      const url = new URL(
        input instanceof realm.Request ? input.url : String(input),
        base,
      );
      const method =
        options?.method ?? (input instanceof realm.Request ? input.method : "GET");
      const block =
        url.origin === origin && method.toUpperCase() === "GET"
          ? findBlock(url.pathname)
          : null;
      if (!block) return nativeFetch(input, options);
      const { file, start, length } = block;
      if (!length || start >= file.size)
        return new realm.Response(null, { status: 416 });
      const end = Math.min(start + length, file.size) - 1;
      const result = await nativeFetch(file.url, {
        headers: { Range: `bytes=${start}-${end}` },
        signal:
          options?.signal ??
          (input instanceof realm.Request ? input.signal : undefined),
      });
      if (result.status === 206)
        return new realm.Response(result.body, {
          headers: { "Content-Type": "application/octet-stream" },
        });
      if (!result.ok) return result;
      const full = await result.blob();
      return new realm.Response(
        full.slice(start, end + 1, "application/octet-stream"),
      );
    };
  }
  const addonRoots = new Set(paths.map((path) => path.split("/").slice(0, 3).join("/")));
  realm.XMLHttpRequest = class extends Native {
    open(method, url, ...args) {
      this.answer = null;
      this.range = null;
      this.method = method.toUpperCase();
      const request = new URL(String(url), base);
      this.path = request.origin === origin ? request.pathname : "";
      let decoded = this.path;
      try { decoded = decodeURIComponent(decoded); } catch { /* Leave invalid paths to the browser. */ }
      this.block = findBlock(this.path);
      const direct = decoded.startsWith("/game/") ? files[decoded.slice(6)] : null;
      this.local = this.method === "GET" ? (this.block?.file || direct) : null;
      const bundle = decoded.match(/^\/blocks\/(Interface\/AddOns\/[^/]+)\/bundle-/);
      this.bundle = this.method === "GET" && bundle && addonRoots.has(bundle[1]);
      return super.open(method, this.local?.url || request.href, ...args);
    }
    setRequestHeader(key, value) {
      if (this.local && key.toLowerCase() === "range") {
        this.range = value;
        return;
      }
      return super.setRequestHeader(key, value);
    }
    send(body) {
      if (this.bundle) {
        this.answer = { status: 404 };
        return;
      }
      if (this.local) {
        let range = this.range;
        if (!range && this.block) {
          const { start, length } = this.block;
          range = "bytes=" + start + "-" + (start + length - 1);
        }
        if (range) super.setRequestHeader("Range", range);
      }
      return super.send(body);
    }
    get status() {
      if (this.answer) return this.answer.status;
      if (this.block && !this.range && super.status === 206) return 200;
      return super.status;
    }
    get readyState() {
      return this.answer ? 4 : super.readyState;
    }
    get responseText() {
      if (this.answer) return "";
      const value = super.responseText;
      return this.path === "/game-manifest.txt" && super.status === 200 &&
        super.readyState === 4 && entries ? value.trimEnd() + "\n" + entries + "\n" : value;
    }
    get response() {
      if (this.answer) return "";
      if (this.path === "/game-manifest.txt" && (!this.responseType || this.responseType === "text")) {
        return this.responseText;
      }
      return super.response;
    }
  };
};

function installLoader(libraryReady, page) {
  const NativeWorker = page.Worker;
  if (typeof NativeWorker !== "function") throw new Error("Worker v kontextu stránky není dostupný.");
  const prepare = async (libraryAddons) => {
    if (cancelled) return { files: {}, spans: [] };
    const active = libraryAddons.filter((addon) => addon.enabled && !loadBlocked(addon));
    if (!active.length) return { files: {}, spans: [], summary: "Žádný vlastní addon není zapnutý." };
    const files = Object.create(null);
    const manifest = await fetch("/game-manifest.txt", { signal: AbortSignal.timeout(10000) });
    if (!manifest.ok) throw new Error("Manifest hry je nedostupný (HTTP " + manifest.status + ").");
    const original = await manifest.text();
    const builtIn = new Set();
    for (const match of original.matchAll(/(?:^|[\t\n])Interface\/AddOns\/([^/\t\r\n]+)\//gim)) {
      builtIn.add(match[1].toLowerCase());
    }
    const addons = active.filter((addon) => !builtIn.has(addon.folder.toLowerCase()));
    const folders = addons.map((addon) => addon.folder);
    const conflicts = active.filter((addon) => builtIn.has(addon.folder.toLowerCase()));
    const skipped = conflicts.length
      ? " Vestavěné addony mají přednost: " + conflicts.map((addon) => addon.folder).join(", ") + "."
      : "";
    if (!folders.length) {
      setStatus("Žádné vlastní addony k načtení." + skipped);
      return { files, spans: [] };
    }
    if (cancelled) return { files: {}, spans: [] };
    for (const addon of addons) {
      for (const [path, data] of Object.entries(addon.files)) {
        files["Interface/AddOns/" + addon.folder + "/" + path] = {
          size: data.size,
          url: URL.createObjectURL(data),
        };
      }
    }
    // Mask cached local-addon records only in reads, preserving every byte position.
    // Persistent blocks.idx is never edited by the extension.
    const spans = [];
    try {
      const root = await navigator.storage.getDirectory();
      const text = await (
        await (await root.getFileHandle("blocks.idx")).getFile()
      ).text();
      let offset = 0;
      for (const line of text.split("\n")) {
        const cols = line.split("\t");
        if (
          cols.length === 5 &&
          folders.some((f) =>
            cols[4]
              .toLowerCase()
              .startsWith("interface/addons/" + f.toLowerCase() + "/"),
          )
        ) {
          const h = line.indexOf("\t") + 1;
          spans.push([offset + h, cols[1].length, 48]);
          const pathAt = line.lastIndexOf("\t") + 1;
          spans.push([offset + pathAt, 1, 35]);
        }
        offset += new TextEncoder().encode(line + "\n").length;
      }
    } catch (e) {
      if (e.name !== "NotFoundError" && e.name !== "SecurityError") throw e;
    }
    if (cancelled) {
      for (const file of Object.values(files)) URL.revokeObjectURL(file.url);
      return { files: {}, spans: [] };
    }
    install(files, location.href, page);
    const summary = "Připravené addony: " + folders.join(", ") + "." + skipped;
    return { files, spans, summary };
  };
  const install = LHInstallOverlay;
  let captured = false;
  let acknowledged = false;
  let observed = 0;
  let failedWorker = "";
  let missed = false;
  let preparedSummary = "";
  let timer;
  const startupTimeout = new Promise((_, reject) => {
    timer = setTimeout(() => reject(new Error("Příprava addonů trvala déle než 20 sekund. Hra pokračuje, importy zůstávají uložené.")), 20000);
  });
  let cancelled = false;
  const ready = Promise.race([libraryReady.then(prepare), startupTimeout]).then((data) => {
    preparedSummary = data.summary || "";
    if (preparedSummary) report();
    return { files: data.files, spans: data.spans };
  }).catch((error) => {
    cancelled = true;
    setStatus("Příprava addonů selhala. " + error.message);
    return { files: {}, spans: [] };
  }).finally(() => clearTimeout(timer));
  function report() {
    if (!preparedSummary) return;
    if (failedWorker) {
      setStatus(preparedSummary + " Worker: " + failedWorker);
    } else if (acknowledged) {
      setStatus(preparedSummary + " Herní worker potvrdil spuštění. Načtení ověř v herním seznamu AddOns.");
    } else if (captured) {
      setStatus(preparedSummary + " Herní worker zachycen; čekám na potvrzení spuštění.");
    } else if (missed) {
      setStatus(preparedSummary + " Herní worker se dosud nepodařilo zachytit. Zaznamenané konstruktory Worker: " + observed + ".");
    } else {
      setStatus(preparedSummary + " Čekám na herní worker.");
    }
  }
  setTimeout(() => {
    missed = true;
    report();
  }, 15000);
  const WrappedWorker = class extends NativeWorker {
    constructor(url, options) {
      observed++;
      const original = new URL(String(url), location.href);
      const workerName = options?.name || "";
      const namedPthread = workerName === "em-pthread" || /^em-pthread[-_]\d+$/.test(workerName);
      const pthreadScript = original.origin === location.origin && /(?:^|\/)pthread(?:[-_.][\w.-]+)?\.js$/i.test(original.pathname);
      if (options?.type === "module" || (!namedPthread && !pthreadScript)) {
        super(url, options);
        return;
      }
      const source = workerBootstrap(original.href, install);
      const wrapper = URL.createObjectURL(new Blob([source], { type: "application/javascript" }));
      try {
        super(wrapper, options);
      } catch (error) {
        URL.revokeObjectURL(wrapper);
        failedWorker = "Zavedení addonu odmítnuto: " + error.message;
        report();
        return new NativeWorker(url, options);
      }
      this.addEventListener("error", (event) => {
        failedWorker = event.message || "Chyba při spuštění herního workeru.";
        URL.revokeObjectURL(wrapper);
        report();
      }, { once: true });
      this.addEventListener("message", function onStarted(event) {
        if (!event.data?.__lhWorkerStarted) return;
        event.stopImmediatePropagation();
        this.removeEventListener("message", onStarted);
        URL.revokeObjectURL(wrapper);
        acknowledged = true;
        report();
      });
      captured = true;
      report();
      ready.then((data) => this.postMessage({ __lhBoot: true, ...data })).catch((error) => {
        setStatus("Hernímu workeru se nepodařilo předat addony. " + error.message);
      });
    }
  };
  // Use the actual page target. Comparing constructors across worlds is not a valid access test.
  if (!Reflect.set(page, "Worker", WrappedWorker) || page.Worker !== WrappedWorker) {
    cancelled = true;
    throw new Error("Prohlížeč nepovolil změnu Worker v kontextu stránky.");
  }
  setStatus("Injektor 0.3.1: registrace Worker provedena; čekám na hru.");
}


function workerBootstrap(original, install) {
  return `
    const queue = [];
    function boot(event) {
      if (!event.data?.__lhBoot) {
        queue.push(event);
        return;
      }
      removeEventListener("message", boot);
      const {files, spans} = event.data;
      if (Object.keys(files).length) (${install.toString()})(files, ${JSON.stringify(original)});
      importScripts(${JSON.stringify(original)});
      if (spans.length && typeof assignWasmImports === "function") {
        const assign = assignWasmImports;
        assignWasmImports = function () {
          assign();
          const io = wasmImports.WebVfsStoreIo;
          wasmImports.WebVfsStoreIo = function (file, write, ptr, count, at) {
            const got = io(file, write, ptr, count, at);
            if (file === 1 && !write && got > 0) {
              for (const [start, len, value] of spans) {
                const lo = Math.max(start, at), hi = Math.min(start + len, at + got);
                if (hi > lo) HEAPU8.fill(value, ptr + lo - at, ptr + hi - at);
              }
            }
            return got;
          };
        };
      }
      postMessage({__lhWorkerStarted: true});
      for (const item of queue) dispatchEvent(new MessageEvent("message", {data: item.data}));
    }
    addEventListener("message", boot);
  `;
}

let gameMessage = "";
let gameStatus;
let statusLine;
let list;
let panel;
let importButton;
let busy = false;

function setStatus(text) {
  gameMessage = text;
  if (gameStatus) gameStatus.textContent = text;
}

function displayError(error) {
  const labels = {
    zip: "Neplatný nebo neúplný ZIP.",
    toc: "V ZIPu chybí rozpoznatelný soubor addonu .toc.",
    unsupported: "ZIP používá nepodporovaný formát, například ZIP64 nebo šifrování.",
    integrity: "Soubor v ZIPu je poškozený.",
    path: "ZIP obsahuje nepovolenou cestu.",
    duplicate: "ZIP obsahuje duplicitní cestu.",
    folder: "Název složky addonu je duplicitní nebo vyhrazený.",
  };
  if (error.name === "QuotaExceededError") return "Prohlížeč nemá dost místa pro uložení addonu.";
  return (labels[error.code] || error.message) + (error.detail ? " " + error.detail : "");
}

function el(tag, label) {
  const node = document.createElement(tag);
  if (label) node.textContent = label;
  return node;
}

function button(label, action) {
  const node = el("button", label);
  node.type = "button";
  node.addEventListener("click", action);
  return node;
}

function render(addons) {
  list.replaceChildren();
  if (!addons.length) list.append(el("p", "Zatím žádné addony."));
  for (const addon of addons) {
    const row = el("article");
    const title = cleanTocText(addon.title) || addon.folder;
    row.append(el("strong", title + (addon.version ? " · " + addon.version : "")));
    const blocked = loadBlocked(addon);
    if (blocked) {
      const client = addon.forever ? "WoW Forever" : "Interface " + (addon.interface || "neuvedeno");
      row.append(el("small", client + " · " + blocked + " Uloženo, vypnuto."));
    } else if (!interfaceVersions(addon).includes(30300)) {
      row.append(el("small", "TOC neuvádí Interface 30300. Kompatibilita není ověřená."));
    }
    if (addon.source) row.append(el("small", addon.source + " · " + (addon.size / MiB).toFixed(1) + " MiB"));
    const controls = el("div");
    if (!blocked) {
      controls.append(button(addon.enabled ? "Vypnout" : "Zapnout", () => {
        void runAction(async (database) => {
          await setEnabled(database, addon.id, !addon.enabled);
          return "Uloženo. Změny se projeví po obnovení hry.";
        });
      }));
    }
    controls.append(button("Odebrat", () => {
      if (!busy && window.confirm("Odebrat addon " + addon.folder + "?")) {
        void runAction(async (database) => {
          await removeAddon(database, addon.id);
          return "Addon odebrán. Změna se projeví po obnovení hry.";
        });
      }
    }));
    row.append(controls);
    list.append(row);
  }
}

async function runAction(action, failurePrefix = "") {
  if (busy) return;
  busy = true;
  importButton.disabled = true;
  list.inert = true;
  try {
    const database = await library;
    const message = await action(database);
    render(await readAddons(database));
    statusLine.textContent = message;
  } catch (error) {
    statusLine.textContent = failurePrefix + displayError(error);
  } finally {
    busy = false;
    list.inert = false;
    importButton.disabled = false;
  }
}

function mount() {
  const host = el("div");
  const shadow = host.attachShadow({ mode: "open" });
  host.id = "lasthavens-addon-manager";
  const css = el("style");
  css.textContent = [
    "*{box-sizing:border-box}",
    "button{font:15px system-ui;background:#23314c;color:#fff;border:1px solid #71819d;border-radius:6px;padding:8px 12px;min-height:44px}",
    "dialog{font:15px system-ui;color:#fff;background:#182233;border:1px solid #71819d;border-radius:8px;padding:12px;width:min(360px,calc(100vw - 24px));max-height:80vh;overflow:auto}",
    "dialog::backdrop{background:transparent}",
    "header,article div{display:flex;align-items:center;gap:8px}",
    "header{justify-content:space-between;margin-bottom:8px}",
    "article{border-top:1px solid #596783;padding:8px 0}",
    "article div{margin-top:6px}",
    "small{display:block;color:#ffdd99}",
    "p,strong,small{overflow-wrap:anywhere}",
    "p:empty{display:none}",
  ].join("\n");
  panel = el("dialog");
  panel.setAttribute("aria-label", "Správce addonů");
  const header = el("header");
  header.append(el("strong", "Lasthavens – addony"), button("Zavřít", () => panel.close()));
  const input = el("input");
  input.type = "file";
  input.hidden = true;
  importButton = button("Importovat ZIP", () => input.click());
  input.addEventListener("change", () => {
    const file = input.files[0];
    input.value = "";
    if (!file || busy) return;
    statusLine.textContent = "Načítám " + file.name + "…";
    void runAction(async (database) => {
      const items = await importZip(file, (percent) => {
        statusLine.textContent = file.name + " · " + percent + " %";
      });
      statusLine.textContent = "Ukládám " + file.name + "…";
      await saveImported(database, items);
      const names = items.map((item) => item.title).join(", ");
      return "Importováno: " + names + ". K načtení zapnutých addonů obnov hru.";
    }, "Import selhal. ");
  });
  statusLine = el("p");
  statusLine.setAttribute("role", "status");
  gameStatus = el("p", gameMessage);
  list = el("div");
  panel.append(header, input, importButton, statusLine, gameStatus, list);
  shadow.append(css, panel);
  document.body.append(host);
}

function showManager() {
  if (!document.body) {
    document.addEventListener("DOMContentLoaded", showManager, { once: true });
    return;
  }
  if (!panel) mount();
  if (!panel.open) panel.showModal();
  if (!busy) void runAction(() => statusLine.textContent);
}

GM_registerMenuCommand("Otevřít správce addonů", showManager);
const library = openLibrary();
library.catch((error) => setStatus("Úložiště addonů se nepodařilo otevřít. " + displayError(error)));

try {
  const page = typeof unsafeWindow !== "undefined" && unsafeWindow ? unsafeWindow : window;
  installLoader(library.then(readAddons), page);
} catch (error) {
  setStatus("Inicializace injektoru 0.3.1 selhala: " + displayError(error));
}

})();
