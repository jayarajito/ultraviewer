# How the JustKeep codebase works

A guided tour for someone new to this repo. Written 2026-12-17 for client v0.3.0.
For current status and commands see `docs/handoff.md`; for old history see `docs/progress-history.md`.

> Scope note: sections 1-4 and 6-9 describe files in THIS repo and were read directly.
> Section 5 (RustDesk internals) is a map of the upstream code we build on, based on its file layout, our
> logs and the parts our patches touch. It is not a full audit of RustDesk.

---

## 1. The big idea

JustKeep is **not written from scratch**. It started as **RustDesk 1.5.1** (open source, AGPL-3.0). Since
2026-12-19 the full client source is **forked into this repo at `client/rustdesk/`** and we edit it directly
(see `client/rustdesk/UPSTREAM.md`). The build no longer downloads anything from the RustDesk repository.

```
 this repo
 ┌──────────────────────────────────────────────────────────────────────────┐
 │ client/rustdesk/            OUR client source (fork of RustDesk 1.5.1,   │
 │   src/, libs/, flutter/       hbb_common inlined). Edit freely.          │
 │ client/apply-jkr-patches.ps1  kept: already applied to the fork; re-runs │
 │ client/src/jkr_update*.rs     skip. Syncs client/VERSION. Still works on │
 │ client/branding/out/          a fresh upstream checkout (-Vendor <path>).│
 │ client/VERSION                                                           │
 │ server/Dockerfile ──builds──▶ vendor/rustdesk-server (still upstream,    │
 │ helm/jkr-server               pinned; NOT yet forked)                    │
 └──────────────────────────────────────────────────────────────────────────┘
```

Git history of the fork: commit `20eb126` = unmodified upstream import; `d3ef925` = our patches applied. So
`git diff 20eb126 -- client/rustdesk` always shows every change we made to RustDesk.

Ownership in plain terms: you can change any file in `client/rustdesk`. You own the copyright of your changes;
the original code stays RustDesk's under AGPL-3.0, so the whole app stays AGPL-3.0 (keep their notices, publish
the source to whoever gets the app). Merging upstream fixes is optional and manual (`UPSTREAM.md`).

Two kinds of change, both fine:
- **Direct edits** in `client/rustdesk` (normal code changes). Recommended for anything new.
- **The patch script** (`apply-jkr-patches.ps1`, anchored, idempotent edits). Kept as requested. Note: it
  copies `client/src/jkr_update*.rs` and `client/branding/out/*` into the fork, so edit those **originals**, not
  the copies, or the script/CI guard will overwrite/flag them. CI runs the script and fails if it would change
  anything, so the fork and the script cannot silently drift apart.

## 2. How a remote session works (runtime)

Every PC runs the same app. It can be the controlled side, the controller, or both.

```
   Controller PC                 Our server (k8s node, jkr.jayarajnarayanan.in)         Controlled PC
  ┌─────────────┐   1. "where is ID X?"   ┌───────────────────────┐   register ID    ┌─────────────┐
  │  JustKeep   │ ──────────────────────▶ │ hbbs  (ID/rendezvous) │ ◀────────────── │  JustKeep   │
  │  (Flutter   │ ◀────────────────────── │  TCP 21115/21116      │                 │  (service + │
  │   UI + Rust)│   2. peer address       │  UDP 21116            │                 │   UI)       │
  │             │                         └───────────────────────┘                 │             │
  │             │ ═══ 3a. direct P2P (NAT hole punch), end-to-end encrypted ══════▶ │             │
  │             │                         ┌───────────────────────┐                 │             │
  │             │ ─── 3b. if P2P fails ─▶ │ hbbr  (relay) 21117   │ ─────────────▶ │             │
  └─────────────┘                         └───────────────────────┘                 └─────────────┘
```

1. At start the app registers its ID with **hbbs** (log: `start rendezvous mediator of jkr.jayarajnarayanan.in`,
   `Tested nat type`). The ID is generated on first run and stored in the config folder.
2. The controller types an ID + password. hbbs tells both sides how to reach each other.
3. They try a **direct connection** (UDP/TCP hole punching). If that fails they go through **hbbr**, which only
   forwards encrypted bytes. The media and input are end-to-end encrypted (NaCl); the server never sees them.
4. The server runs with `-k _`: it only accepts clients that present the server's key. The **public key is baked
   into the client** (`RS_PUB_KEY`), so a client built by us can only talk to our server.

On the controlled PC, once a session is authorised:
- screen is captured (DXGI, falling back to GDI), encoded (H.264/H.265 hardware if possible, else VP8/VP9/AV1),
  and streamed;
- mouse and keyboard events from the controller are injected with Windows APIs;
- clipboard, file transfer, audio, chat travel over the same encrypted channel.

## 3. Repository layout (what is committed)

| Path | What it is |
|---|---|
| `client/VERSION` | Single source of truth for our version (`0.3.0`). Everything else is derived from it. |
| `client/rustdesk/` | **Our client source** (forked RustDesk 1.5.1 + our changes). Build from here. |
| `client/apply-jkr-patches.ps1` | Anchored, idempotent edits (already applied to `client/rustdesk`; also usable on a fresh upstream checkout). |
| `client/src/jkr_update.rs` | Our update check (I/O: GitHub API call, 12 h timer, pushes result to the UI). |
| `client/src/jkr_update_logic.rs` | Pure decision logic for the update check (version parsing, pick newest release). Unit-tested. |
| `client/branding/make-icons.ps1` | Generates the placeholder "JK" icon set into `client/branding/out/` (committed). |
| `server/Dockerfile` | Builds hbbs/hbbr from source into a small non-root image. |
| `server/docker-compose*.yml` | Local dev server (our image) and the original upstream-image setup (for revert). |
| `helm/jkr-server/` | Helm chart that deploys the server to Kubernetes (`values-int.yaml`, `values-prod.yaml`). |
| `.github/workflows/` | CI/CD: `ci.yml`, `client-build.yml`, `deploy-int.yml`, `deploy-prod.yml` (+ README). |
| `scripts/` | Local build, test, packaging and ops helpers (section 7). |
| `docs/` | `handoff.md` (resume here), `progress-history.md`, this file. |
| `.kiro/steering/` | Short project notes Kiro loads each session (architecture, tech stack, summary log). |
| `README.md`, `LICENSE` | Public readme; AGPL-3.0 text. |
| `vendor/`, `tools/`, `dist/`, `existingapp/` | **Git-ignored**: old upstream checkouts (`vendor/rustdesk` no longer used for builds; `vendor/rustdesk-server` still used by the server build), local toolchains (Flutter, NASM), built zips, a reference pipeline. |

## 4. The client patch script, step by step

`client/apply-jkr-patches.ps1 -Key <server public key> [-ServerHost ...] [-AppName JustKeep] [-Repo owner/name] [-DryRun]`

It uses a helper `Edit-Line file anchor replacement label`: find the anchor text **exactly once**, replace it,
and treat "replacement already present and anchor gone" as already applied. `-DryRun` only checks the anchors.

| Group | What changes | Why |
|---|---|---|
| Server + key | `PROD_RENDEZVOUS_SERVER`, `RENDEZVOUS_SERVERS`, `RS_PUB_KEY` in `libs/hbb_common/src/config.rs` | Fresh installs work with no setup and cannot reach RustDesk's public servers. |
| App name | `APP_NAME = "JustKeep"` | A custom name changes the config folder (`%APPDATA%\JustKeep`), Windows service name, install folder, tray. |
| No phone-home | version-check URL emptied; `do_check_software_update` redirected; `get_api_server` returns empty; `admin.rustdesk.com` removed | Upstream would send a hardware fingerprint to api.rustdesk.com and upload heartbeats/sysinfo. |
| Locked settings | `OVERWRITE_SETTINGS` pins server, key, relay and API server | Settings > Network becomes read-only so users cannot change servers. |
| Branding | tab title, "About JustKeep", links to this repo, English strings (`en.rs`: "RustDesk" → name), icons | Looks like our product. Other languages still say RustDesk. |
| Exe metadata | `Runner.rc` + `Cargo.toml` winres: ProductName, **FileDescription** (Task Manager), CompanyName (Publisher) | What Windows shows in Task Manager, firewall dialogs, file properties. `LegalCopyright` is intentionally left (AGPL requires crediting upstream). |
| Version sync | `Edit-VersionField` writes `client/VERSION` into `Cargo.toml`, `Cargo.lock` and `flutter/pubspec.yaml` | Three independent version strings exist; if they diverge, About shows a wrong number or `cargo --locked` fails. |
| Update check | copies `jkr_update*.rs` into `src/`, registers the module, fills `@JKR_REPO_OWNER@` etc. | Our own "new version" banner. |
| Minimize to tray | minimize button calls `windowManager.hide()` on an **installed** copy; checkbox in Settings > General | The installed copy has a tray icon to bring the window back; a portable copy has none, so it minimizes normally. |
| UI tweaks | show "Check for software update on startup", hide upstream "auto update" | We never self-update. |

### The update check (our only new feature)

```
 startup / every 12 h
   └─ common::do_check_software_update()  ── patched to call ──▶  jkr_update::check()
        └─ GET https://api.github.com/repos/<owner>/<repo>/releases?per_page=20
             └─ jkr_update_logic::select_update(json, current_version, "https://github.com/<owner>/<repo>/releases/")
                  • skips drafts
                  • parses tags like v0.3.0 → (0,3,0); only strictly newer counts
                  • only accepts URLs that start with our releases prefix (a bad response cannot redirect the UI)
             └─ Some(url) → SOFTWARE_UPDATE_URL = url + push event "check_software_update_finish" to the Flutter UI
                              → the existing home-screen banner appears, its button opens the release page
```
Nothing is downloaded or installed automatically. A **private** repo returns 404 to anonymous clients, which is
treated as "no update", so the repo must be public for the banner to work. The pure logic lives in its own file
so `scripts/test-update-logic.ps1` (and CI job `client-update-logic`) can unit-test it without building the app.

## 5. RustDesk internals (map of the upstream code)

`client/rustdesk` (our fork) has two halves joined by a bridge:

- **Rust core** (`src/`, `libs/`), compiled into `librustdesk.dll`.
- **Flutter UI** (`flutter/`), compiled into the exe (`rustdesk.exe`, shipped to users as `JustKeep.exe`).
- **`flutter_rust_bridge`** generates glue (`src/bridge_generated.rs`, `flutter/lib/generated_bridge.dart`).
  These files are git-ignored upstream, so **our build must generate them first** (frb 1.80.1 + cargo-expand 1.0.95).

Key Rust files:

| File / folder | Role |
|---|---|
| `src/main.rs`, `core_main.rs` | Entry points and command-line handling (`--service`, `--server`, `--tray`, `--cm`, `--install`…). One exe plays several roles. |
| `src/server.rs`, `src/server/service.rs` | The "server" side (the controlled PC): starts services, each a loop that streams one kind of data. |
| `src/server/video_service.rs` | Screen capture loop: creates the capturer (DXGI, then GDI fallback), chooses encoder, sends frames. |
| `src/server/display_service.rs`, `input_service.rs` | Monitor list and resolution; applying remote mouse/keyboard input. |
| `src/server/audio_service.rs`, `clipboard_service.rs` | Audio and clipboard streaming. |
| `src/server/connection.rs` | One incoming session: auth, permissions, option updates, close. |
| `src/rendezvous_mediator.rs` | Talks to hbbs: registers the ID, NAT tests, answers connection requests. |
| `src/client.rs`, `src/ui_session_interface.rs` | The controller side: connects, decodes video, sends input. |
| `src/ipc.rs` | Named pipes between the processes (UI ↔ service ↔ connection manager). |
| `src/platform/windows.rs` | Windows specifics: service install/uninstall, shortcuts, registry (Uninstall entry), firewall rules. |
| `src/ui_cm_interface.rs` | "Connection manager" window shown when someone connects to you. |
| `libs/hbb_common` (submodule) | Config, protobuf messages, networking, `APP_NAME`, `RS_PUB_KEY`. Most patched constants live here. |
| `libs/scrap` | Screen capture (`dxgi`, `gdi`) and video codecs (vpx, aom, hwcodec/ffmpeg). |
| `libs/enigo` | Keyboard/mouse injection. `libs/clipboard`, `libs/virtual_display`, `libs/remote_printer`: as named. |
| `flutter/lib/desktop/…` | Desktop UI: home page, settings page, remote session page and toolbar, tabs. |
| `flutter/lib/common.dart`, `models/` | Shared UI helpers and state; `mainGetLocalBoolOptionSync` etc. read the options. |

> Screen capture in detail (DXGI vs GDI, the video loop, encoders, log lines): `docs/SCREEN-CAPTURE.md`.

### Processes on an installed Windows machine

```
 JustKeep Service (Windows service, SYSTEM)  ← runs before login; can capture login screen and UAC
   └─ spawns, into the user's session:
        • JustKeep.exe --server      capture + input for the active desktop
        • JustKeep.exe --cm          connection manager window
        • JustKeep.exe --tray        tray icon
 JustKeep.exe (UI)  ← the window you see (Flutter)
```
This is why **Install** matters: a portable copy runs as your user only, so it cannot show the lock screen or
elevated (UAC) windows, and it stops when you log out. Logs seen during troubleshooting:
`%APPDATA%\JustKeep\log\` (user) and `C:\Windows\ServiceProfiles\LocalService\AppData\Roaming\JustKeep\log\`
(service side: `server\`, `service\`, `check-hwcodec-config\`).

## 6. The server (`server/`, `helm/jkr-server`)

- **Image** (`server/Dockerfile`): stage 1 builds `hbbs`, `hbbr`, `rustdesk-utils` from `vendor/rustdesk-server`
  (`cargo build --release --locked`); stage 2 is `debian:bookworm-slim`, user `10001`, state in `/data`
  (keypair `id_ed25519`, peer DB `db_v2.sqlite3`). One image, two commands.
- **Privacy patch**: at build time `sed` deletes the `check_software_update()` call from hbbs (upstream would POST
  a hardware fingerprint to api.rustdesk.com daily). The build fails if the patch does not apply.
- **Chart** (`helm/jkr-server`): one pod with two containers.
  - `hbbs` runs `hbbs -p <rendezvous> -r <RELAY_HOST>:<relay> -k _`. A start-up `getent ahosts` check refuses to
    start if the relay host does not resolve (hbbs would silently drop it and hand clients an empty relay list).
  - `hbbr` waits until hbbs has created the key, then runs `hbbr -p <relay> -k _` (avoids a key race).
  - `hostNetwork: true` (the cluster has no load balancer, and hbbs sees real client IPs), `Recreate` strategy
    (one fixed set of host ports + one `ReadWriteOnce` volume), non-root, read-only root filesystem, caps dropped.
  - Prod: ports 21115-21119, volume on the `Retain` storage class so the **server key survives**; int: 22115-22119.
  - **The server private key is the identity of the whole system**: clients pin its public key. If it is lost,
    every client is rejected. It is backed up outside git.
- **Image pulls**: the cluster pulls from ECR with a `docker-registry` secret `ecr-pull`. ECR tokens last 12 h;
  the deploy workflows refresh the secret. After idle periods use `scripts/refresh-ecr-pull-secret.ps1`.

## 7. CI/CD (`.github/workflows/`)

| Workflow | Trigger | What it does |
|---|---|---|
| `ci.yml` | push/PR to `development`, `main` | helm lint + render + kubeconform, hadolint, Python tests (SG script), update-logic unit tests, shellcheck, actionlint. |
| `deploy-int.yml` | push to `development` touching `server/`, `helm/`, … or manual | Build image from source, smoke-test it, push to ECR with the git SHA tag, then deploy to `jkr-int` (opens the AWS security group for the runner IP temporarily). |
| `deploy-prod.yml` | manual, from `main` only | Promotes an **existing** int-tested image SHA to `jkr-prod`; warns that `Recreate` causes a short outage; checks the public key did not change. |
| `client-build.yml` | manual | `check-inputs` → `bridge` (generate frb files on Ubuntu) → `build` (windows-2022: builds `client/rustdesk` from this repo, patch script as a no-change guard, Flutter 3.24.5, Rust 1.75, vcpkg static deps, `build.py --flutter --hwcodec`, `verify-client.ps1`, `package-client.ps1`) → `release` (draft pre-release with the zip). Input `release_tag` must equal `v<client/VERSION>`. |

Third-party actions are pinned to full commit SHAs. (A stale pin of `flutter-action` once made the build fail only
after the long Rust compile; there is now a fail-fast "Check Flutter is usable" step.)

## 8. Scripts (`scripts/`)

| Script | Purpose |
|---|---|
| `env.ps1` | Dot-source to set up the build environment (VS DevShell, vcpkg, LLVM, NASM, project-local Flutter 3.24.5) without changing system PATH. |
| `shortpath-build.ps1` | Creates junction `C:\jkr` → repo and builds from there (avoids MAX_PATH). Stops running clients first. |
| `build-pyonly.ps1` | Runs only `build.py` with stderr merged (works around PS 5.1 treating cargo warnings as fatal when output is redirected). |
| `build-client.ps1`, `install-deps.ps1`, `install-ffmpeg-static.ps1`, `generate-bridge.ps1`, `get-flutter.ps1`, `extract-flutter.ps1`, `reset-flutter-snapshot.ps1` | One-time/legacy toolchain setup steps. |
| `verify-client.ps1` | Static ship checks on a build folder: our host + key present, upstream hosts/key absent, exe metadata (ProductName, FileDescription, CompanyName, version), update-check repo. Run in CI too. |
| `package-client.ps1` | Zips the Release folder as `dist\JustKeep-<ver>-win-x64.zip` (+ sha256), renaming the exe to `JustKeep.exe`. |
| `debug-run-client.ps1` | Starts the built client with stdout/stderr captured and takes a screenshot (diagnose black windows). |
| `test-update-logic.ps1`, `py-test.ps1` | Unit tests for the update logic and the SG script. |
| `build-server*.ps1`, `build-server-image.ps1`, `smoke-test-server-image.*`, `dev-server-*.ps1`, `run-server-native.ps1` | Build/run/test the server locally. |
| `helm-verify.ps1/.sh` | Offline Helm lint/render/schema checks. |
| `refresh-ecr-pull-secret.ps1` | Renew the ECR pull secret and restart the pod. |
| `whitelist-public-ip/` | Adds/removes the CI runner's IP in the AWS security group, tagged so it never clashes with other apps. |
| `client-setup.ps1`, `set-server.ps1`, `open-firewall.ps1`, `set-network-private.ps1` | Early M0 helpers for pointing stock clients at a server and opening Windows Firewall. |

## 9. Releasing a client version

1. Edit `client/VERSION` (e.g. `0.3.1`), then run `client\apply-jkr-patches.ps1 -Key <pubkey>` once: it writes the
   version into `client/rustdesk/Cargo.toml`, `Cargo.lock` and `flutter/pubspec.yaml`. Commit those changes
   (CI fails if the script would still change something).
2. Make your code changes directly in `client/rustdesk` (or via the patch script).
3. Local check (optional): `flutter pub get` in `client/rustdesk/flutter` (env from `scripts\env.ps1`), then
   `scripts\build-pyonly.ps1` (or `shortpath-build.ps1`), `verify-client.ps1`, `package-client.ps1`, test the zip
   (portable and installed).
4. Commit, push to `development`.
5. Actions → *Build client (Windows)* → release ON, `release_tag = v<VERSION>`.
6. Review and publish the draft release. Installed older versions (≥ 0.2.0) show the update banner within 12 h.

## 10. Things that surprise people

- **Changing the app name changes everything on the user's PC** (config folder, service, install dir, ID and
  permanent password). Old and new installs coexist; there is no migration.
- **The client source is `client/rustdesk` (committed).** `vendor/rustdesk` is an old, disposable upstream
  checkout, useful only to compare with upstream. `vendor/rustdesk-server` is still the server build source.
- **Edit the originals** `client/src/jkr_update*.rs` and `client/branding/out/*`; the patch script copies them into
  the fork.
- **The client is locked to our server** and cannot be pointed elsewhere from the UI (`OVERWRITE_SETTINGS`).
- **Minimize-to-tray only works on installed copies.**
- **Build gotchas** (full list in `docs/handoff.md`): Flutter must be 3.24.5; build from `C:\jkr`; stop running
  clients before rebuilding; a broken Pub cache produces a black window (`MissingPluginException`); moved folders
  need git `safe.directory` entries; never run `cargo update -p rustdesk --precise`.
- **Licence**: AGPL-3.0. Anyone who receives the binary must be able to get the corresponding source, so the repo
  should be public when distributing.
- **Known open issue**: one remote window showing black during a session (likely an app that blocks screen capture);
  parked, see `docs/handoff.md`.
