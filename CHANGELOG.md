# Changelog — Marina (OpenPak Wii emulator, fork of Dolphin)

Only OpenPak's changes are listed; everything else is upstream Dolphin. `git log` stays the
source of truth.

## v0.1.1 — 2026-11-29

- Cherry-picked 14 upstream Dolphin Tier 1 bug, crash, and security fixes:
  - CPU hang on quick stop (`0436c9f60eb1`), null HID source crash in `WiimoteDevice` (`4dcc95c37d84`),
    and MEM1 filtering for IOS/MIOS ELF loading (`d706251c3e13`)
  - Bounds and validation fixes for legacy LZO savestates (`f662e8585f32`), FIFO memory updates
    (`a95137ad33a8`), and dynamic input texture regions (`fbe996f380c7`)
  - Monotonic clock in IOS socket polling (`045f3fea5551`), uninitialized cubeb device collection UB
    fix (`8169c72ce63b`), and SDL3 `SDL_RegisterEvents` error check (`6071d649e798`)
  - Qt fixes for `ToolTipWidget` stale timer crash (`cee23f7af6b1`), `CheatsManager` thread-safety
    crash (`016e11d73621`), `FilesystemWidget` context menu use-after-free (`3ad596102a29`), and
    `GLX11Window` event mask override (`fc58424b3c3b`)
  - Android fix for online system update after a disc system update (`c513c109fa3c`)

## v0.1.0 — 2026-11-04

- Wii redirect resolves with the network profile's full precedence: `never` names reach the real
  internet, per-name overrides win their own address, then suffix families (apex included,
  case-insensitive) go to the server address; unit-tested (`OpenPakRedirectTest`)
- dolphin-emu-nogui fetches the Wii network profile at launch, like the Qt build

## Fork point

- Forked from `openpak/dolphin` v0.2.4 as branch `marina`: firmware-first Wii emulator with
  the OpenPak WFC redirect, launch-time network profile and website sign-in for cloud saves
