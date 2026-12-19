# How screen capture works (Windows)

Deep dive into one part of `docs/CODEBASE.md`. Everything here is **upstream RustDesk 1.5.1 code** (we do not patch
it yet, but since the fork you can edit it directly in `client/rustdesk`). File and line references were read in
the upstream code at commit `04360797`, which is identical to `client/rustdesk` for these files;
line numbers will move if upstream is upgraded. Written 2026-12-17.

## 1. Where it runs

Capture happens on the **controlled PC**, inside the `--server` process (started by the JustKeep Windows service
when installed). The controller only receives encoded frames. For each monitor the server starts one **video
service** named `monitor0`, `monitor1`, ... (`video_service.rs: get_service_name`, `new`).

```
 Windows desktop
      │  (1) capture: DXGI Desktop Duplication  (fallback: GDI BitBlt)
      ▼
 raw BGRA pixels  (libs/scrap/src/dxgi/mod.rs, dxgi/gdi.rs)
      │  (2) convert BGRA → YUV (I420 / I444) with libyuv        frame.to(encoder.yuvfmt(), ...)
      ▼
 YUV frame
      │  (3) encode: HW (NVENC / QSV / AMF via ffmpeg) or SW (VP8 / VP9 / AV1)   libs/scrap/src/common/codec.rs
      ▼
 VideoFrame protobuf message
      │  (4) send to every connection subscribed to this service   sp.send_video_frame(msg)
      ▼
 encrypted network stream → controller decodes and draws it
```

## 2. The main loop: `video_service.rs: run()` (line ~597)

`run()` is called by the generic service runner and loops while the service is subscribed (`while sp.ok()`).

**Setup (before the loop)**
1. `get_capturer()` → `get_capturer_monitor()` (~452): lists monitors (`Display::all()`), picks index `current`,
   logs `#displays=…, width=…, name:\\.\DISPLAY1` (you saw this line in the remote laptop's log).
2. `create_capturer()` (~323): normally goes to `portable_service::client::create_capturer`, which returns a normal
   `scrap::Capturer` (log: `Create capturer dxgi|gdi`). Special cases:
   - **Privacy mode on** (`privacy_mode_id > 0`): uses the legacy Magnification-API capturer
     (`privacy_mode::win_mag`) so the local screen can be blanked while the helper still sees it.
   - **Portable service running**: a helper process captures the primary display and hands frames over through
     **shared memory** (`portable_service.rs`, `CapturerPortable`). This is how a *non-installed* copy can still see
     elevated windows (UAC prompts) after the user approves the helper.
3. If the setting **"Capture screen using DirectX"** is off (`enable-directx-capture=N`,
   `scrap::codec::enable_directx_capture()`), `run()` calls `c.set_gdi()` immediately
   (log: `disable dxgi with option, fall back to gdi`).
4. `setup_encoder()` (~1067) chooses the codec (see section 5).

**Per iteration**
1. `check_qos()` (~1465): reads the target frame interval (`spf`) and quality from `VIDEO_QOS`; changes the encoder
   quality or asks for a restart when the controller's preference changes.
2. Restart triggers: if something changes that needs a new capturer/encoder, the loop does `bail!("SWITCH")`.
   The service runner logs `Error of monitor0 service: SWITCH` (**this ERROR line is normal**, it is a restart, not
   a failure) and calls `run()` again. Causes seen in the logs: resolution change, codec change, new subscriber,
   privacy-mode change, desktop change (`Desktop changed`), UAC switch.
3. `c.frame(spf)` grabs one frame (blocks up to `spf`).
4. If a frame arrived and is `valid()`: optional screenshot handling → `frame.to(encoder.yuvfmt(), ...)` converts
   pixels → `handle_one_frame()` (~1277) encodes and sends.
5. Error handling (this is the interesting part):

| Result of `c.frame()` | What the loop does |
|---|---|
| `Ok(frame)` | Convert, encode, send. |
| `WouldBlock` (nothing changed on screen) | **Re-sends the last YUV** up to 10 times (some encoders need steady input) and lets `static_refresh` re-encode. If DXGI keeps returning nothing for >3 tries, **switches to GDI** (`No image, fall back to gdi`). |
| `ConnectionReset` (DXGI "access lost": desktop switch, UAC, lock screen, mode change) | Restart the DXGI capturer (`SWITCH`) up to a recovery limit within a time window; after that falls back to GDI (`dxgi access lost after N restarts…`). |
| Any other error on DXGI | `c.set_gdi()` and continue (`dxgi error, fall back to gdi`). |
| Any error on GDI | Return the error; the service restarts. |

`handle_one_frame()` also protects against encoder trouble: after 3 consecutive encode failures (or a failure on the
first frame) a **hardware encoder is disabled** and the loop restarts with a software one. The
`encode fail: no valid frame` lines in the remote log are the VP8/VP9 encoder reporting that it produced no
output for that input; they are retried, not fatal.

## 3. The two capture backends (`libs/scrap/src/dxgi/`)

### DXGI Desktop Duplication (`mod.rs`, `Capturer::new`, line ~75)
This is the default and fastest path.
1. `D3D11CreateDevice` on the **adapter that owns the monitor** (`display.adapter`). On a laptop with Intel +
   NVIDIA graphics this is whichever GPU the monitor is attached to.
2. `IDXGIOutputDuplication` is created for that output (`duplicate_output`, ~199). If that fails, the constructor
   already falls back to GDI (`Fallback to GDI`).
3. Each frame (`load_frame`, ~440): `AcquireNextFrame(timeout)`. If `LastPresentTime == 0` nothing was drawn →
   `WouldBlock`. Otherwise the frame is mapped to CPU memory: directly when Windows already has the desktop in system
   memory (`fastlane`, `MapDesktopSurface`), else through a staging copy (`ohgodwhat`, ~470).
4. Rotated monitors are rotated back with libyuv (`ARGBRotate`). HDR desktops are tone-mapped to SDR (`hdr.rs`).
5. With a hardware (VRAM) encoder, `frame()` can return a **GPU texture** (`Frame::Texture`) instead of a CPU pixel
   buffer, skipping a GPU→CPU copy. GDI cannot do this, so switching to GDI while using a VRAM encoder triggers a
   `SWITCH` to a RAM encoder (`changed to gdi when using vram`).

Why DXGI is fast: Windows reports **dirty/moved regions** and only presents a new frame when something changed.
Why it can fail: Duplication is tied to the desktop/session and the output's GPU; lock screen, UAC (secure desktop),
display-mode changes and some GPU/driver combinations invalidate it (`ACCESS_LOST`).

### GDI (`gdi.rs`, `CapturerGDI`)
The compatibility fallback.
1. `CreateDCW(<monitor name>)` → device context for the monitor; a compatible memory DC + bitmap of the same size.
2. Each frame: `BitBlt(..., SRCCOPY | CAPTUREBLT)` copies the screen into the bitmap (`CAPTUREBLT` includes layered
   windows but can make the cursor blink, per the code comment), then `GetDIBits` copies pixels into a `Vec<u8>`.
3. GDI always returns a frame, so `get_pixelbuffer` compares it with the previous one
   (`would_block_if_equal`) and reports `WouldBlock` when nothing changed. That compare plus the full copy is why
   **GDI uses more CPU** than DXGI.

## 4. Displays, cursor, resolution

- `display_service.rs` keeps the monitor list; `try_broadcast_display_changed` (called every ~1 s and on errors)
  sends the controller a new display list when size/position/count changed (log: `Displays changed`). Some
  resolution changes are intentional: RustDesk can temporarily change the remote resolution to match the viewer
  (log: `Change resolution of '\\.\DISPLAY1' to (1680,1050)` and `Restore resolution` on disconnect).
- The **mouse cursor is not part of the video**. It is sent as a separate service (`mouse_cursor`) and drawn by the
  controller (the "show remote cursor" option decides whether it is also shown).
- `start_uac_elevation_check` (~1362): for a **non-installed, non-root** copy, a thread polls every second whether
  the UAC consent process (`consent.exe`) is running or the foreground window is elevated. The video loop uses this
  to switch capture mode (`check_uac_switch`), because a normal-user process cannot capture the secure desktop.
  An installed service runs as SYSTEM and does not need the workaround.

## 5. Encoding and rate control

- `setup_encoder` → `get_encoder_config` (~1099) → `Encoder::new` (`libs/scrap/src/common/codec.rs`).
  The codec is **negotiated with the controller** (`prefer: Auto|VP9|H264|...`; log `used preference: Auto, encoder: H265`).
  Auto prefers hardware H.265/H.264 if the machine passed the hardware test (`check-hwcodec-config` log), else
  VP9/VP8, with AV1 available. If creating an encoder fails, it falls back to **VP9** (`Failed to create encoder… fallback to VP9`).
- `libs/scrap/src/common/hwcodec.rs` / `vram.rs` hold hardware encoders (QSV/NVENC/AMF through ffmpeg).
  `vpxcodec.rs`, `aom.rs` hold the software ones.
- `video_qos.rs` adapts **quality and frame rate** from controller feedback (round-trip time, delay, user
  quality setting). The loop reads it each iteration (`check_qos`) and may change bitrate live or restart.
- `VideoFrameController` waits for the controller to acknowledge frames before sending more, so a slow link does
  not queue up stale video.

## 6. Reading a capture log

Server-side log (`...\LocalService\AppData\Roaming\JustKeep\log\server\JustKeep_rCURRENT.log`):

| Line | Meaning |
|---|---|
| `new video service: monitor0` | A controller subscribed; capture starts. |
| `#displays=1, current=0, ... name:\\.\DISPLAY1` | Monitor chosen. |
| `Create capturer dxgi\|gdi` | Capturer being built (DXGI first). |
| `new encoder: HWRAM(... "hevc_qsv" ...)` / `VPX(... VP9 ...)` | Encoder picked. |
| `gdi: false` | DXGI is active (`true` means GDI). |
| `Error of monitor0 service: SWITCH` | Planned restart of the capture loop (not a crash). |
| `switch due to codec changed, H265 -> VP9` | Controller chose another codec. |
| `Displays changed` / `Change resolution…` | Resolution adaptation. |
| `encode fail: no valid frame` | Encoder gave no output for one frame; retried. |
| `disable dxgi with option, fall back to gdi` | "Capture screen using DirectX" is off. |
| `dxgi access lost… / dxgi error, fall back to gdi` | DXGI failed; GDI took over. |

## 7. Relation to the "one window is black" issue

In the parked black-window case the remote log showed a normal DXGI capture and successful encoding for every
codec, and switching to GDI did not help. Both backends read the **composed desktop image from Windows**, so a
window that Windows itself renders black for capture (an app that opted out of screen capture or DRM-protected
video) is black to both. That is consistent with the logs but it was **not proven** (we never learned which app it
was). A GPU-specific cause would normally be fixed by GDI or by the Graphics-settings change, which did not help.
If this is resumed, start with: which app, and does Win+Shift+S show it black on the remote PC.

## 8. Where to change things (if you ever want to)

Capture is not changed yet. To change it, edit the files directly in `client/rustdesk` (our fork) and commit.
Likely places:
- default to GDI: change the `enable_directx_capture()` default in `libs/scrap/src/common/codec.rs` (~882).
- frame rate / quality limits: `src/server/video_qos.rs`.
- capture a specific window instead of the monitor: not supported upstream on Windows; would need a new capturer
  (e.g. Windows Graphics Capture) implementing `TraitCapturer` in `libs/scrap`.
