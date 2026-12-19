---
inclusion: always
---

# Progress Log (short summary)

Full detailed history: `docs/progress-history.md` (read only when you need old details).
Current state, commands and gotchas: `docs/handoff.md`. Keep THIS file short (it is loaded into every session).

## Status (2026-12-17)
- Client **JustKeep v0.3.0** (renamed from JustKeepRemote, icon "JK"): built locally and in CI, user-tested, release
  release drafted by CI (user was publishing it; confirm on GitHub Releases).
- **Client source is now OUR FORK in `client/rustdesk`** (2026-12-19): upstream 1.5.1 imported unmodified (commit
  20eb126), our patches applied and committed (d3ef925). Build + CI use it; no upstream fetch. Patch script kept
  (re-runs skip; CI guard fails if it would change anything). Server (`vendor/rustdesk-server`) not forked yet. Based on RustDesk 1.5.1 (AGPL-3.0), patched by `client/apply-jkr-patches.ps1`.
- Fork CI guard fix pending push: `apply-jkr-patches.ps1` now explicitly `exit 0` after success. GitHub's pwsh
  step had a stale `$LASTEXITCODE=1`; all edits were skipped but the workflow treated the script as failed.
- Server (hbbs+hbbr) runs on the shared kubeadm cluster via Helm chart `helm/jkr-server`:
  prod `jkr.jayarajnarayanan.in` ports 21115-21119 (ns jkr-prod), int 22115-22119 (ns jkr-int).
  `development` branch -> deploy-int; `main` -> prod only (manual). ECR pull secret expires in 12h:
  `scripts/refresh-ecr-pull-secret.ps1 -Namespace jkr-int|jkr-prod`.
- Open/parked: one remote window shows black in a session (capture blocked by that app, unresolved, parked by user).

## Milestones
- M0 build RustDesk client+server from source, 2-PC control proven (2026-10-29).
- M1 server image + Helm + CI/CD; int and prod deployed and client-tested (2026-10-31).
- M2 client: server+key baked in, no phone-home, rebranded, settings locked, CI build (2026-10-31).
- M6 installer/service: Install + permanent password + login-screen access tested (2026-10-31).
- v0.2.0 update check against own GitHub releases + minimize-to-tray (installed copy only).
- v0.2.1 About-page version fix; v0.2.2 exe Publisher fix.
- v0.3.0 rename to JustKeep (new config dir/service; installs side by side with 0.2.x, no migration);
  FileDescription = JustKeep (Task Manager); CI fix: flutter-action pinned v2.24.0.

## Key lessons (details in history)
- Build Flutter 3.24.5 from a short path (C:\jkr junction); stop running clients before building.
- Windows PS 5.1 + `*> log` kills build at cargo's stderr warnings: use `scripts/build-pyonly.ps1`.
- After moving folders: git "dubious ownership" -> add `safe.directory`; broken Pub cache -> delete empty dirs,
  `flutter pub get`, delete `flutter/.dart_tool` + `flutter/build` (else black window, MissingPluginException).
- Never `cargo update -p rustdesk --precise`. Prod cluster is shared: never apply without explicit approval.
- The repo must be public for the client's update check (anonymous GitHub API).

## Next
- Optional: other-language strings, code signing / MSI, real icon artwork, own update download.
