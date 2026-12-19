# Forked RustDesk client source (JustKeep)

This folder is **our own copy** of the RustDesk client source. We edit it directly; there is no submodule and
no build-time dependency on the upstream repository.

## Origin
- Imported 2026-12-17 from https://github.com/rustdesk/rustdesk at commit
  `04360797addc71138ea30e6c630c073811d9a1d5` (RustDesk 1.5.1).
- `libs/hbb_common` inlined (was a git submodule) from https://github.com/rustdesk/hbb_common at commit
  `fae47e024dd83cef6aaecde0aa7d11731df11649`.
- The first commit that adds this folder is the **unmodified** upstream source. Every later commit touching this
  folder is a JustKeep change, so `git log -- client/rustdesk` and `git diff <import commit> -- client/rustdesk`
  show exactly what we changed.

## How our changes are made
- Direct edits in this folder (normal code changes, reviewed in git).
- `client/apply-jkr-patches.ps1` (kept on purpose). It was run once on this folder; on re-runs every edit reports
  `skip (already applied)`. It still works against a fresh upstream checkout:
  `client\apply-jkr-patches.ps1 -Key <pubkey> -Vendor <path to a rustdesk checkout>`.
  `client/VERSION` is still the single source of the version; the patch script writes it into `Cargo.toml`,
  `Cargo.lock` and `flutter/pubspec.yaml` here, so run it after bumping VERSION.

## Merging an upstream fix later (optional, our decision)
1. Get the upstream diff between the commit above and the new upstream commit, e.g. in a scratch clone:
   `git diff 04360797 <new-commit> > upstream.diff` (and the same for hbb_common, applied under `libs/hbb_common`).
2. Apply it here with three-way merge: `git apply -3 --directory=client/rustdesk upstream.diff`.
3. Resolve conflicts, build, test, then update the commit IDs in this file.

## Licence
AGPL-3.0 (see `LICENCE` here and the repo root `LICENSE`). Keep the upstream copyright notices. Anyone who receives
a JustKeep binary must be able to get this source.
