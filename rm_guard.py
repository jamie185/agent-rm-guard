"""rm_guard: stop recursive deletes of "/", top-level folders and your protected paths in Python.

Wraps shutil.rmtree and os.removedirs. Loaded automatically by the rm_guard.pth file that install.sh
puts in site-packages, so every Python process (scripts, tests, AI agents) gets it without code changes.

Refused:
  - "/" and every top-level folder (/home, /opt, /srv, /etc, ...)
  - any depth-2 folder outside the scratch tops (/tmp, /var, /dev, /run, /mnt, /media), e.g. /home/alice, /usr/bin
  - $HOME and its important dot-folders, plus anything in RM_GUARD_PROTECT (colon-separated paths)
  - any parent of a protected path
Allowed: ordinary project and temp folders (/home/alice/project/build, /tmp/x, /var/tmp/y).
One deliberate delete of a protected path: RM_GUARD_ALLOW=<that exact absolute path>.
"""
import os
import shutil

__version__ = "0.1.0"

SCRATCH_TOP = {"tmp", "var", "dev", "run", "mnt", "media"}


def protected_paths():
    home = os.path.normpath(os.path.expanduser("~"))
    base = {"/", "/var/lib/docker", "/usr/local", home}
    for d in (".ssh", ".gnupg", ".config", ".local", ".claude", ".codex"):
        base.add(os.path.join(home, d))
    for p in os.environ.get("RM_GUARD_PROTECT", "").split(":"):
        if p.strip():
            base.add(os.path.normpath(os.path.abspath(os.path.expanduser(p.strip()))))
    return base


def refused(path):
    """Return the normalised path if deleting it recursively must be refused, else None."""
    try:
        p = os.path.normpath(os.path.abspath(os.fspath(path)))
    except Exception:
        return None
    if os.environ.get("RM_GUARD_ALLOW") == p:
        return None
    parts = [x for x in p.split("/") if x]
    if len(parts) <= 1:
        return p
    protected = protected_paths()
    if p in protected:
        return p
    if len(parts) == 2 and parts[0] not in SCRATCH_TOP:
        return p
    for q in protected:
        if q != "/" and q.startswith(p + "/"):
            return p
    return None


def _check(path):
    bad = refused(path)
    if bad is not None:
        raise PermissionError(
            f"rm_guard: refusing recursive delete of {bad!r} (protected path). "
            f"If this is truly intended: RM_GUARD_ALLOW={bad}"
        )


_orig_rmtree = shutil.rmtree


def rmtree(path, *args, **kwargs):
    if not isinstance(path, int):
        _check(path)
    return _orig_rmtree(path, *args, **kwargs)


rmtree.avoids_symlink_attacks = getattr(_orig_rmtree, "avoids_symlink_attacks", False)
rmtree.__wrapped__ = _orig_rmtree

_orig_removedirs = os.removedirs


def removedirs(name):
    _check(name)
    return _orig_removedirs(name)


def install():
    shutil.rmtree = rmtree
    os.removedirs = removedirs


if os.environ.get("RM_GUARD_DISABLE") != "1":
    install()
