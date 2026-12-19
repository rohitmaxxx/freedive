# 022: Linux client

| Field | Value |
|---|---|
| Status | In progress |
| Platforms | Linux x86_64 (X11 and Wayland); pure parts tested on any OS |
| Inventory IDs | LNX-01, LNX-02, LNX-03, LNX-04, LNX-05, LNX-06, LNX-07, LNX-08, LNX-09, LNX-10 |
| Related specs | 021-windows-client (shared core WIN-01 to WIN-11), 008-input-modes, 007-kill-switch-and-user-takeover, 023-installers-and-packaging, 025-benchmarks-and-e2e-harness |
| Last reviewed | 2026-12-19 |

## 1. Feature overview

`freedive-linux` (`clients/linux/`) is the headless Linux client. It uses the shared core (`clients/core`: argument parser, session loop, mode gate, consent, owner proof, privacy policy; specified in 021) and adds Linux backends: X11 capture (root window + RandR; Composite pixmaps in Private mode), Wayland capture through the ScreenCast portal and PipeWire (optional `pipewire` cargo feature), AT-SPI accessibility for the bound app only, Background acting through AT-SPI only, Drive input code (XTest / RemoteDesktop portal, refused by the CLI), and a stop monitor (XInput2 raw events, or the GlobalShortcuts portal on Wayland). OS calls are behind `cfg(target_os = "linux")`; pure rules are unit-tested on any OS.

## 2. Business requirements

- BR-1: Linux users can run Freedive tasks in dry-run, Background (one app) or Guide mode on X11 or Wayland.
- BR-2: Accessibility and capture never reach apps other than the bound target in Private mode; password text is never read.
- BR-3: Acting is only possible when the user has a working way to stop the agent.
- BR-4: Users on small GPUs/CPUs can shrink screenshots to speed up local vision models.

## 3. Functional requirements

| ID | Requirement | Source (file/symbol) | Inventory ID |
|---|---|---|---|
| FR-1 | Accept the shared core flags (see 021 FR-1 to FR-11) plus `--max-width N` (320 to 7680; default cap 1920 px; screenshots scaled down by a whole factor), removed before the shared parser; a repeated flag is refused | `clients/linux/src/lib.rs` `take_max_width`, `MAX_WIDTH_RANGE`; `clients/linux/src/pixels.rs` | LNX-01 |
| FR-2 | Detect the session from `WAYLAND_DISPLAY` / `DISPLAY`: X11, Wayland or none; Wayland wins when both are set | `clients/linux/src/display.rs` | LNX-02 |
| FR-3 | X11 capture: root window plus RandR monitors for full screen; Private mode uses the target's own window pixmaps (Composite) on black, windows chosen by `_NET_CLIENT_LIST_STACKING` + `_NET_WM_PID` + `/proc` start time; a window counts only after Damage reports a full redraw since its pixmap was made (and again after map or resize) | `clients/linux/src/x11.rs`, `clients/linux/src/windows.rs` | LNX-03 |
| FR-4 | Wayland capture: ScreenCast portal (monitor source full screen, window source Private), PipeWire stream linked only to the portal's node (`pipewire-serial`, or the session's node id when the remote lists it; never another node); SHM or linear DMA-BUF; wait up to 5 s for the first frame; frame dimensions used when the portal omits the size; portal calls time out at 10 s, dialog answers at 120 s. Behind the `pipewire` feature | `clients/linux/src/portal.rs`, `portal_dbus.rs`, `pw.rs` | LNX-04 |
| FR-5 | `--private NAME` matches `/proc` comm, executable name, WM_CLASS or AT-SPI app name; `pid:N` selects one process; two matching instances refused; waits for an app that registers late | `clients/linux/src/target.rs`, `clients/linux/src/proc.rs` | LNX-05 |
| FR-6 | AT-SPI over zbus, walking only connections whose pid (and start time) is the target, re-checked for every bus name; password (protected) text never listed or read; full-screen runs never touch AT-SPI | `clients/linux/src/atspi.rs`, `atspi_dbus.rs`, `ax.rs` | LNX-06 |
| FR-7 | Background acting uses only AT-SPI Action (a press-like action, never "action 0"/unknown actions), EditableText and Component.GrabFocus; coordinate input refused; stale objects refused | `clients/linux/src/input.rs`, `clients/linux/src/ax.rs` | LNX-07 |
| FR-8 | Drive input via XTest (refused while the user holds a modifier) or the RemoteDesktop portal; key names to keysyms and evdev buttons. Code present; the CLI refuses drive | `clients/linux/src/x11.rs`, `keysyms.rs`, `portal_dbus.rs` | LNX-08 |
| FR-9 | Stop monitor: XInput2 raw events (XTest-device events count as the agent's); on Wayland the GlobalShortcuts portal stop shortcut (default Super+Esc), counted only when the compositor reports the keys it bound; portal app id `FREEDIVE_APP_ID` (default `ai.freedive.app`). Without a working monitor only dry-run and guide run | `clients/linux/src/monitor.rs` | LNX-09 |
| FR-10 | Xvfb end-to-end harness: private D-Bus session, at-spi2-core, two GTK fixture windows; with `FREEDIVE_PYTHON` also the full client against the brain | `clients/linux/scripts/e2e.sh`, `clients/linux/fixtures/gtk_fixture.py`, `clients/linux/tests/xvfb_e2e.rs` | LNX-10 |

## 4. Non-functional requirements

- `make check-linux` type-checks and clippy-checks all Linux code except `pw.rs` from macOS; `pw.rs` needs libpipewire-0.3 and clang.
- Pinned deps: `x11rb =0.13.2`, `zbus =5.13.2`, `jpeg-encoder =0.6.1`, `pipewire =0.9.2` (optional); `--locked`.
- The brain gives a local model server up to 300 s per read; a timeout names `--max-width`.
- Portal timeouts: 10 s per call, 120 s per dialog; first PipeWire frame within 5 s; a failed format negotiation stops at once.

## 5. User journeys

1. X11 dry-run: `freedive-linux --text "scroll down"` → recipients printed → Enter → root-window frames → planned events, nothing posted.
2. Private Background on X11: `freedive-linux --mode background --private gedit --text "type hello"` → target resolved (ambiguity refused) → AT-SPI EditableText insert → pointer untouched.
3. Wayland: same commands → ScreenCast portal dialog → PipeWire frames; GlobalShortcuts stop shortcut registered.
4. Slow local model: `--max-width 1280` → 960 px frames on a 1920-wide screen.
5. No stop monitor available → Background refused; dry-run still runs.

## 6. UI requirements

Terminal only, plus the desktop portal dialogs (ScreenCast window/monitor pick, GlobalShortcuts) owned by the compositor. Shared core strings are in 021 section 6. A failed shortcut registration is named only when binding fails.

## 7. API requirements

- CLI: `freedive-linux [--brain URL] [--text TEXT] [--mode dry-run|background|guide] [--private NAME|pid:N] [--max-width N] [--seconds N] [--fake] [--yes]`; exit codes as 021 FR-2.
- Wire: as 021 section 7 with `platform: "linux"` (derived from the client name).
- D-Bus: org.freedesktop.portal.ScreenCast, RemoteDesktop, GlobalShortcuts; AT-SPI registry.
- Env: `FREEDIVE_APP_ID`, `WAYLAND_DISPLAY`, `DISPLAY`; tests `FREEDIVE_LINUX_E2E`, `FREEDIVE_PYTHON`.

## 8. Data requirements

- `~/.freedive/client-consent.json` (shared core).
- No keys stored; keys come from the shell environment of the AppImage/client.
- Frames: JPEG, RGB from ZPixmap / BGRx / RGBx, black canvas outside targets in Private mode.

## 9. Security requirements

- SEC-1: Private mode fails closed; X11 windows need a live owning process and are shown only after a full redraw.
- SEC-2: AT-SPI reads only the target's connection; protected text never listed.
- SEC-3: PipeWire never links to a node the portal did not hand out (no camera fallback).
- SEC-4: Background never posts coordinates; unknown actions never pressed.
- SEC-5: No acting without a working stop monitor.
- Wayland Private mode binds to the user's pick in the portal dialog (the portal does not report the owning process).

## 10. Acceptance criteria

| AC | Criterion | Covers FR |
|---|---|---|
| AC-1 | `--max-width` is removed before the shared parser, range 320 to 7680, repeated flag refused | FR-1 |
| AC-2 | Frame width defaults to 1920 and follows the flag | FR-1 |
| AC-3 | Pixel conversion handles X11 and PipeWire layouts; downscale and JPEG encode | FR-1, FR-3, FR-4 |
| AC-4 | Session detection returns X11, Wayland or none from the environment | FR-2 |
| AC-5 | An X11 window counts only after Damage covers it, again after map or resize; owners need a live process and private sources are the target's only | FR-3 |
| AC-6 | PipeWire links by the portal serial; an unlisted serial or node id is refused | FR-4 |
| AC-7 | First-frame wait times out with a clear error; missing portal bounds come from the first frame; failed format negotiation stops at once | FR-4 |
| AC-8 | Only a linear modifier lets a DMA-BUF be read; plain format offered first | FR-4 |
| AC-9 | Target resolution picks one instance, refuses ambiguity and waits for a late app | FR-5 |
| AC-10 | `/proc` start time parses even with odd command names | FR-5 |
| AC-11 | The AT-SPI walk visits only the target and never reads password text | FR-6 |
| AC-12 | Background never posts coordinates; unknown actions never pressed; stale objects refused | FR-7 |
| AC-13 | Key names, characters and buttons map to keysyms/evdev | FR-8 |
| AC-14 | XInput2 raw events map and XTest input is tagged as the agent's | FR-9 |
| AC-15 | The stop shortcut counts only with keys the compositor bound; portal app id defaults to `ai.freedive.app` and can be overridden | FR-9 |
| AC-16 | Without a stop monitor, dry-run keeps running and acting modes are refused | FR-9 |
| AC-17 | A run without `--text` builds no screen backend | FR-1 |
| AC-18 | Xvfb end-to-end: real X11 + AT-SPI backends against GTK fixtures | FR-3, FR-5, FR-6, FR-7, FR-10 |
| AC-19 | Wayland portal + PipeWire capture works on a real compositor session | FR-4 |
| AC-20 | Wayland GlobalShortcuts stop shortcut stops a run on a real compositor | FR-9 |

## 11. Test scenarios

| AC | Test file | Test function(s) | Suite |
|---|---|---|---|
| AC-1 | clients/linux/src/lib.rs | `max_width_is_taken_out_before_the_shared_parser` | Rust |
| AC-2 | clients/linux/src/lib.rs | `the_frame_width_defaults_to_1920_and_follows_the_flag` | Rust |
| AC-3 | clients/linux/src/pixels.rs | `converts_x11_and_pipewire_layouts`, `downscales_and_encodes_jpeg` | Rust |
| AC-4 | clients/linux/src/display.rs | `detects_the_session` | Rust |
| AC-5 | clients/linux/src/windows.rs | `a_window_counts_only_after_damage_covers_it_and_again_after_map_or_resize`, `owners_need_a_live_process_and_private_sources_are_the_targets_only` | Rust |
| AC-6 | clients/linux/src/portal.rs | `a_portal_serial_is_linked_by_serial_even_when_its_node_id_names_another_node`, `a_portal_serial_the_remote_does_not_list_is_refused`, `without_a_serial_an_unlisted_node_id_is_refused` | Rust |
| AC-7 | clients/linux/src/portal.rs | `first_frame_wait_times_out_with_a_clear_error`, `first_frame_supplies_missing_portal_bounds_before_ready`, `a_failed_format_negotiation_stops_at_once_with_a_clear_error` | Rust |
| AC-8 | clients/linux/src/pw.rs | `only_a_linear_modifier_lets_a_dma_buf_be_read`, `the_plain_format_is_offered_first_and_linear_dma_buf_second` (compiled only with the `pipewire` feature on Linux) | Rust (feature-gated) |
| AC-9 | clients/linux/src/target.rs | `resolves_one_instance_and_refuses_ambiguity`, `waits_for_an_app_that_registers_late` | Rust |
| AC-10 | clients/linux/src/proc.rs | `parses_start_time_even_with_odd_command_names` | Rust |
| AC-11 | clients/linux/src/atspi.rs | `walks_only_the_target_and_never_reads_password_text`, `protected_text_is_never_listed` | Rust |
| AC-12 | clients/linux/src/input.rs; clients/linux/src/atspi.rs; clients/linux/src/ax.rs | `background_never_posts_coordinates`; `an_unknown_action_is_never_pressed_in_any_language`; `acts_on_the_listed_object_and_refuses_stale_ones` | Rust |
| AC-13 | clients/linux/src/keysyms.rs | `names_chars_and_buttons` | Rust |
| AC-14 | clients/linux/src/monitor.rs | `raw_events_map_and_xtest_is_tagged` | Rust |
| AC-15 | clients/linux/src/monitor.rs | `the_stop_shortcut_needs_keys_the_compositor_bound`, `the_portal_app_id_defaults_and_can_be_overridden` | Rust |
| AC-16 | clients/linux/src/lib.rs | `a_dry_run_without_a_stop_monitor_keeps_running`, `disclosure_platform_and_the_stop_monitor_rule` | Rust |
| AC-17 | clients/linux/tests/bare_launch.rs | `a_run_without_text_builds_no_screen_backend` | Rust |
| AC-18 | clients/linux/tests/xvfb_e2e.rs | `xvfb_end_to_end` (Linux only; skipped unless `FREEDIVE_LINUX_E2E=1`, set by `clients/linux/scripts/e2e.sh`) | Rust (env-gated) |
| AC-19 | none | none; `portal.rs`/`pw.rs` unit tests cover the rules only | manual |
| AC-20 | none | none; `monitor.rs` unit tests cover the rules only | manual |

## 12. Implementation status

- Status: In progress. Shipped as a preview in the AppImage. AC-1 to AC-7 and AC-9 to AC-17 are mapped to automated tests; verified by the automated suite run of 2026-12-19.
- Inventory IDs covered: LNX-01 to LNX-10.
- Date: 2026-12-19.

Unverified ACs:

| AC | Why unverified | What would verify it |
|---|---|---|
| AC-8 | `pw.rs` tests compile only on Linux with the `pipewire` feature; not part of a macOS run | `cargo test -p freedive-linux --features pipewire` on Linux (CI `linux-e2e`) |
| AC-18 | `xvfb_e2e.rs` is `cfg(target_os = "linux")` and skips unless `FREEDIVE_LINUX_E2E=1` | `make e2e-linux` on Linux with Xvfb, at-spi2-core, PyGObject |
| AC-19 | `clients/README.md`: the Wayland portals have never run at runtime on a real system | Run on a real GNOME/KDE/wlroots Wayland session |
| AC-20 | Same; GlobalShortcuts portal never exercised at runtime | Real Wayland session with GlobalShortcuts support |

Known gaps (not ACs): Drive input (LNX-08) is unreachable because `parse_args` refuses `--mode drive`; no Linux credential store integration (keys from the shell only); the `draw` capability is a TODO for the Rust clients.
