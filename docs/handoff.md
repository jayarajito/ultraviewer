# Hand-off: how to resume after a lost session

## Current state (update this block)
- Date: 2026-12-17. Project MOVED out of OneDrive to
  `C:\Users\JAYARAJ\Development\Projects\UltraviewerClone\ultraviewer` (old OneDrive copy still exists on disk).
- Git: branch `development`, HEAD 1bd9bc7 "v0.2.2: fix exe Publisher/CompanyName" = origin/development (pushed).
  Untracked and not committed: `.kiro/hooks/`, `.kiro/steering/session-start.md`, `docs/handoff.md` (session-guard files).
- Session guard installed for this project (autosave-wip-commit + keep-handoff-current hooks, session-start steering).
- v0.2.2 status per progress-log: built/verified locally; CI run (client-build, release_tag v0.2.2) and release publish
  not confirmed. Check GitHub Actions/Releases before repeating.
- Stale `C:\jkr` junction deleted (link only; old copy intact). `shortpath-build.ps1` will recreate it to the new path.
- RENAME IN PROGRESS: app name JustKeepRemote -> JustKeep, version bumped to 0.3.0 (client/VERSION). Edited (uncommitted):
  apply-jkr-patches.ps1 (AppName default), verify-client.ps1, package-client.ps1, shortpath-build.ps1, client-build.yml,
  README.md, jkr_update*.rs, make-icons.ps1. Not built or run yet. Server/helm/docs names left as JustKeepRemote.
  Effect: new config dir %APPDATA%\JustKeep, new service/install dir, exe JustKeep.exe; it installs SIDE BY SIDE with
  v0.2.x (no settings migration). Local rebuild needs vendor/rustdesk reset to pristine first (anchors already patched).
  Release: commit+push to development, run client-build with release_tag v0.3.0.
- ✅ v0.3.0 LOCAL BUILD OK (2026-12-17): app name JustKeep, icon "JK" (make-icons.ps1). verify-client ALL PASS
  (ProductName/CompanyName JustKeep, ProductVersion 0.3.0+68, our host/key, no rustdesk.com). Packaged
  First zip (b6223d30...) showed a BLACK window: Dart MissingPluginException (path_provider, package_info,
  device_info) because flutter/.dart_tool/dart_plugin_registrant.dart was generated while the Pub cache was broken.
  Fixed: deleted flutter/.dart_tool + flutter/build, pub get, build-pyonly.ps1. UI renders (ID shown, Powered by JustKeep).
  New zip dist\JustKeep-0.3.0-win-x64.zip sha256 48ed218009472581be3b066347f4201dc6f23bc4761e2829a88df51d3c9983bd.
  Debug helper: scripts\debug-run-client.ps1 (captures Flutter stdout + screenshot). NOT committed.
- CI fork build FAILED before compilation in patch-script guard: script successfully said all changes were already applied,
  but CI entered the `pwsh` step with stale `$LASTEXITCODE=1`; invoking a .ps1 without explicit `exit 0` preserves it.
  Fixed apply-jkr-patches.ps1 with explicit `exit 0` after success; also reports copied update/icon files as skip vs ok.
  Reproduced locally with `$LASTEXITCODE=1` before invocation: now exits 0 and leaves fork unchanged. Commit/push pending;
  re-run client-build release OFF after push.
- ✅ OPTION B DONE (2026-12-19): client source forked into client/rustdesk (import 20eb126 = pristine upstream,
  d3ef925 = our patches). Scripts + client-build.yml now build client/rustdesk (no upstream checkout; patch script
  runs as a no-change guard). Rust target moved from vendor/rustdesk. Local build from the fork OK, verify-client
  ALL PASS, starts with no Dart errors; zip sha256 02edd2a6...647a. NOT yet run in CI, NOT pushed.
  Local build now: env.ps1 + `flutter pub get` in C:\jkr\client\rustdesk\flutter, then scripts\build-pyonly.ps1.
  Server source (vendor/rustdesk-server) NOT forked yet - ask user.
- (was) DECISION PENDING (user wants to own/modify all source, not rely on upstream RustDesk): options A keep patch script,
  B fork vendor/rustdesk(+hbb_common, rustdesk-server) into this repo and edit directly, C rewrite modules (e.g.
  capture via Windows Graphics Capture). AGPL: forks stay AGPL with notices; only fully self-written code can be
  relicensed. Asked user: goal (B+C-selected vs full rewrite) and the list of changes from their research.
- Screen-capture walkthrough written: docs/SCREEN-CAPTURE.md (linked from CODEBASE.md).
- Codebase tour written: docs/CODEBASE.md (architecture, patch script, server/Helm, CI, scripts, release steps).
- Kiro "Large always-included steering" warning fixed: .kiro/steering/progress-log.md (51 KB) moved to
  docs/progress-history.md; the steering file is now a ~2.5 KB summary (steering total 51 KB -> 16 KB). Uncommitted.
- Black window on remote aishu-laptop (ID 1640317417, installed): remote logs (E:\JustkeepLogs) show capture (DXGI)
  + encode working (hevc_qsv, VP9, VP8 tried), no capture errors; laptop has hybrid graphics (Intel + NVIDIA).
  Diagnosis: the app window rendered on the NVIDIA GPU is not captured by DXGI duplication on the Intel-attached
  display (known Optimus issue). Advised: set that app to "Power saving" in Windows Graphics settings, or turn off
  its hardware acceleration. User did both (Edge accel off + Power saving): STILL black. Next try: on the REMOTE,
  Settings > General > untick "Capture screen using DirectX" (option enable-directx-capture=N -> video_service.rs:648
  falls back to GDI capture). User: GDI also did NOT help. Since both DXGI and GDI show it black, the window most
  likely excludes itself from capture (SetWindowDisplayAffinity / DRM). PARKED by user (2026-12-17), unresolved.
  If resumed: ask which app, Win+Shift+S test on the remote, fresh logs with DirectX capture off.
- ✅ CI client-build v0.3.0 SUCCEEDED after the flutter-action fix (created a draft prerelease). NEXT: user publishes
  the existing draft "JustKeep v0.3.0" (edit draft > Publish), not a new release.
- (earlier) CI client-build for v0.3.0 FAILED in "Build the client": `'flutter' is not recognized` after a 9 min Rust build.
  Cause: subosito/flutter-action v2.12.0 unzips with `unzip`, missing on current windows-2022 images (fixed upstream
  in v2.24.0). Fix: pinned v2.24.0 (65e58227) + new fail-fast "Check Flutter is usable" step. Committed locally;
  user pushes (my git push hangs on the credential prompt), then re-runs client-build release_tag v0.3.0.
- ✅ v0.3.0 USER-CONFIRMED (Task Manager shows JustKeep). wip commits squashed into one "v0.3.0" commit, pushed to
  development (triggers ci only; deploy-int is path-filtered to server/helm). NEXT: user runs client-build workflow
  with release ON + release_tag v0.3.0, then publishes the draft release.
- Installed v0.3.0: minimize-to-tray CONFIRMED by user. Task Manager showed "JustKeep Remote Desktop" (exe
  FileDescription) -> patch now sets FileDescription = "JustKeep" (Runner.rc + Cargo.toml), verify-client checks it.
  Service "JustKeep Service", shortcuts, Apps&features (Publisher JustKeep) already OK. Rebuilt, ALL PASS; new zip
  sha256 0fc4da0f82fd993a0f2be0878d7a02b832ae1c2cc6b501151b688d15dee55f89. package-client.ps1 now only blocks on a
  client running from the build folder (installed copy no longer blocks packaging).
- User tested v0.3.0 portable: opens, connected to a remote PC. DECISION: hide-on-minimize stays INSTALLED-ONLY
  (portable has no tray icon); no portable tray work. NEXT: user tests minimize on an installed copy, then commit/push
  + client-build release_tag v0.3.0.
- Server: jkr-int pod running again after scripts/refresh-ecr-pull-secret.ps1 (in Git Bash use forward slashes). NEXT: user tests the zip (icon, title, About, Ready, connect), then commit/push
  to development and run client-build with release_tag v0.3.0.
  Build fixes hit: (a) Pub cache had ~16 hosted + all git packages EMPTY (folders present, files gone) -> Dart
  "Error when reading ... cannot find the path"; fixed by deleting the empty dirs in %LOCALAPPDATA%\Pub\Cache
  (hosted\pub.dev dirs without pubspec.yaml, and git\* except git\cache) then `flutter pub get`.
  (b) Running shortpath-build.ps1 with output redirected (`*> log`) dies silently right after "python build.py":
  PS 5.1 + ErrorActionPreference=Stop turns cargo's stderr warning into a terminating error. Use
  scripts\build-pyonly.ps1 (cmd /c merges stderr, EAP=Continue) after shortpath-build has done pub get.
  Fix hit: moved folders were owned by Administrators -> git "dubious ownership" made Flutter say "Unable to find git".
  Added global safe.directory for vendor/rustdesk, hbb_common and tools/flutter-3.24.5/flutter (real path and C:/jkr path).
- SERVER DOWN (2026-12-17): user had scaled jkr-server to 0. jkr-int scaled back to 1 -> ImagePullBackOff
  (ECR token in secret `ecr-pull` expired; it is only refreshed by deploy workflows; image no longer cached on node).
  jkr-prod still 0/0 replicas. Fix script written: scripts\refresh-ecr-pull-secret.ps1 -Namespace jkr-int|jkr-prod
  (refreshes secret with local aws creds, rollout restart). Awaiting user OK before touching the cluster.
- Earlier next steps: (1) (done) junction removed, (2) confirm whether v0.2.2 was released,
  (3) run client-build workflow with release_tag v0.2.2 if not, (4) user checks exe Company name = JustKeepRemote.

## What was done in the move session (2026-12-17)
1. Moved project from `C:\Users\JAYARAJ\OneDrive\Development\Projects\UltraviewerClone\ultraviewer`
   to `C:\Users\JAYARAJ\Development\Projects\UltraviewerClone\ultraviewer`.
2. User ran `git config --global --add safe.directory C:\Users\JAYARAJ\Development\Projects\UltraviewerClone\ultraviewer`.
3. User ran `powershell -NoProfile -File "$HOME\.kiro\session-guard\install-session-guard.ps1" -Project <new path>`.
   It registered the project and created the two hooks, `.kiro/steering/session-start.md` and this file.
4. CPU watchdog (once per PC): `powershell -NoProfile -File "C:\Users\JAYARAJ\.kiro\session-guard\cpu-watchdog.ps1"`
   Add `-StopGradle` to also stop Gradle daemons when CPU is high.
5. Verified in the new location: `vendor/`, `tools/`, `dist/` exist; git history intact. No new high-CPU events
   were read from cpu-events.log (file absent or no entries for this project).

## Commands
- Local client build: `scripts\shortpath-build.ps1` (builds via junction `C:\jkr`), then `scripts\verify-client.ps1`,
  `scripts\package-client.ps1` -> `dist\JustKeepRemote-<VERSION>-win-x64.zip`.
- Apply branding patches: `client\apply-jkr-patches.ps1 -Key <prod pubkey> [-DryRun]` (idempotent).
- Helm checks: `scripts\helm-verify.ps1`. Update-logic tests: `scripts\test-update-logic.ps1`.
- Server: prod `jkr.jayarajnarayanan.in` ports 21115-21119; int 22115-22119. Branch `development` -> deploy-int, `main` -> prod.
- Recover lost session: `git log --oneline -5` (look for `wip:` commits).

## Gotchas
- **STALE JUNCTION:** `C:\jkr` still points to the OLD OneDrive path. `shortpath-build.ps1` only creates the
  junction if `C:\jkr` is missing, so a build would silently use the old copy. Before building, repoint it:
  `Remove-Item C:\jkr` (removes only the link, not the target) then rerun the script, or
  `New-Item -ItemType Junction -Path C:\jkr -Target <new repo path>`. Comments in the script still mention OneDrive.
- Old OneDrive copy still exists; delete it only after confirming nothing is missing in the new one.
- Stop running `rustdesk.exe`/JustKeepRemote before rebuilding (LNK1104).
- Build from a short path, Flutter 3.24.5 (project-local `tools/`), patch of Flutter VS18 generator, frb 1.80.1.
- Never `cargo update -p rustdesk --precise`; never use Expand-Archive for the Flutter SDK.
- Long one-liners can crash PSReadLine here; use .ps1 files.
- Prod cluster is shared: never kubectl apply/deploy without explicit user approval.
- Repo must be public for the client's update check (GitHub API 404 on private repos).
