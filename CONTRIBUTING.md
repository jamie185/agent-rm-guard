# Contributing

Issues and pull requests are welcome.

- Keep the three guards (`rm_guard.py`, `rm-guard.cjs`, `bin/path-guard`) on the same rules. A change to one needs the same change in the others.
- Add a case to `tests/test.sh` for every rule you add or change, and run it before opening a PR.
- Tests must never run a real delete against a real protected path: use `PATH_GUARD_REAL=/bin/echo`, the `refused()` functions, a decoy that doesn't exist, or a fresh temp folder.
