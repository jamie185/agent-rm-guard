// rm-guard for Node.js: stop recursive deletes of "/", top-level folders and your protected paths.
// Preload it for every Node process: NODE_OPTIONS="--require=/path/to/rm-guard.cjs"
// Wraps fs.rm, fs.rmSync, fs.rmdir, fs.rmdirSync and fs.promises.rm/rmdir (ESM named imports included).
// Same rules as rm_guard.py. One deliberate delete: RM_GUARD_ALLOW=<exact absolute path>.
'use strict';
const fs = require('fs');
const os = require('os');
const path = require('path');

const SCRATCH_TOP = new Set(['tmp', 'var', 'dev', 'run', 'mnt', 'media']);

function protectedPaths() {
  const home = path.resolve(os.homedir());
  const set = new Set(['/', '/var/lib/docker', '/usr/local', home]);
  for (const d of ['.ssh', '.gnupg', '.config', '.local', '.claude', '.codex']) set.add(path.join(home, d));
  for (const p of (process.env.RM_GUARD_PROTECT || '').split(':')) {
    const t = p.trim();
    if (t) set.add(path.resolve(t.replace(/^~(?=$|\/)/, home)));
  }
  return set;
}

function refused(p) {
  let abs;
  try { abs = path.resolve(String(p instanceof URL ? p.pathname : p)); } catch { return null; }
  if (process.env.RM_GUARD_ALLOW === abs) return null;
  const parts = abs.split('/').filter(Boolean);
  if (parts.length <= 1) return abs;
  const prot = protectedPaths();
  if (prot.has(abs)) return abs;
  if (parts.length === 2 && !SCRATCH_TOP.has(parts[0])) return abs;
  for (const q of prot) if (q !== '/' && q.startsWith(abs + '/')) return abs;
  return null;
}

function check(p, opts) {
  if (!opts || !opts.recursive) return;
  const bad = refused(p);
  if (bad) {
    const e = new Error(`rm-guard: refusing recursive delete of '${bad}' (protected path). ` +
      `If truly intended: RM_GUARD_ALLOW=${bad}`);
    e.code = 'EPERM';
    throw e;
  }
}

if (process.env.RM_GUARD_DISABLE !== '1') {
  const origRmSync = fs.rmSync, origRm = fs.rm, origRmdirSync = fs.rmdirSync, origRmdir = fs.rmdir;
  const origPRm = fs.promises.rm, origPRmdir = fs.promises.rmdir;
  fs.rmSync = function (p, opts) { check(p, opts); return origRmSync.apply(this, arguments); };
  fs.rmdirSync = function (p, opts) { check(p, opts); return origRmdirSync.apply(this, arguments); };
  const withCb = (orig) => function (p, opts, cb) {
    try { check(p, typeof opts === 'object' ? opts : null); } catch (e) {
      const done = typeof opts === 'function' ? opts : cb;
      if (done) return process.nextTick(done, e);
      throw e;
    }
    return orig.apply(this, arguments);
  };
  fs.rm = withCb(origRm);
  fs.rmdir = withCb(origRmdir);
  fs.promises.rm = async function (p, opts) { check(p, opts); return origPRm.apply(this, arguments); };
  fs.promises.rmdir = async function (p, opts) { check(p, opts); return origPRmdir.apply(this, arguments); };
  try { require('module').syncBuiltinESMExports(); } catch { /* older Node */ }
}
Object.defineProperty(fs, '__rmGuardRefused', { value: refused, enumerable: false });
module.exports = { refused };
