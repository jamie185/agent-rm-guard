# agent-rm-guard

Stops AI coding agents (and your own scripts) from recursively deleting `/`, top-level folders or the paths you care about. One rule set, enforced in three places: Python, Node.js and the shell.

```
$ python3 -c "import shutil; shutil.rmtree('/')"
PermissionError: rm_guard: refusing recursive delete of '/' (protected path). If this is truly intended: RM_GUARD_ALLOW=/
```

## Why

On 14 Nov 2026 an AI agent ran a self-test on a production Linux server. Its cleanup computed its temp folder's grandparent, which was `/`, and called `shutil.rmtree('/')`. It deleted everything the user could write to before it was killed two minutes later. A month earlier, a quoting bug in an agent's `ssh ... sudo sh -c '...$R/*'` expanded `$R` to nothing and ran `chmod 600 /*`.

Both mistakes were one line, and nothing in the agent's sandbox, the language or the OS stopped them. This guard has run on that server ever since.

## What it refuses

| Call | Refused when the target is |
|---|---|
| `shutil.rmtree`, `os.removedirs` (Python) | `/`, any top-level folder, any depth-2 folder outside `/tmp /var /dev /run /mnt /media`, a protected path, or a parent of one |
| `fs.rm`, `fs.rmSync`, `fs.rmdir`, `fs.promises.rm` with `recursive` (Node, CJS and ESM) | same |
| `rm -r` / `-R` / `--recursive` (shell) | same |
| `chmod`, `chown` (shell) | `/` or any top-level folder; with `-R`, also a protected path |

Protected by default: `$HOME`, `~/.ssh`, `~/.gnupg`, `~/.config`, `~/.local`, `~/.claude`, `~/.codex`, `/usr/local`, `/var/lib/docker`. Add your own with `RM_GUARD_PROTECT=/srv/data:/opt/app` (colon-separated).

Ordinary work is untouched: `rm -rf build/`, `/tmp/x`, `~/project/node_modules`.

## Install

```
git clone https://github.com/jamie185/agent-rm-guard
cd agent-rm-guard && ./install.sh
bash tests/test.sh
```

`install.sh` is per-user and needs no root. For a whole machine, copy `rm_guard.py` and a one-line `rm_guard.pth` (`import rm_guard`) into the system site-packages, link `bin/path-guard` as `/usr/local/bin/{rm,chmod,chown}` (ahead of `/bin` in `PATH` and in sudo's `secure_path`), and set `NODE_OPTIONS=--require=/path/to/rm-guard.cjs` system-wide.

## Escape hatch

One deliberate delete of a protected path: `RM_GUARD_ALLOW=/exact/path rm -rf /exact/path`. Only that exact path is allowed. `RM_GUARD_DISABLE=1` turns the Python and Node guards off for one process.

## Limits

This is a seatbelt, not a sandbox. It stops the common one-line disasters (`rmtree` of a computed path, an empty variable in `rm -rf "$X"/`), not a determined process: `/bin/rm` called by full path, `os.unlink` in a loop or `find -delete` get past it. Run untrusted agent code in a real sandbox (read-only bind mounts, containers) as well.

## Tests

`tests/test.sh` checks every rule with `/bin/echo` standing in for the real tool, so it never runs a real delete on a protected path. Real deletes only hit a decoy that doesn't exist or a fresh temp folder.

## License

MIT
