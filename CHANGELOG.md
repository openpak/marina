# Changelog — Marina (OpenPak Wii emulator, fork of Dolphin)

Only OpenPak's changes are listed; everything else is upstream Dolphin. `git log` stays the
source of truth.

## v0.1.0 — 2026-11-04

- Wii redirect resolves with the network profile's full precedence: `never` names reach the real
  internet, per-name overrides win their own address, then suffix families (apex included,
  case-insensitive) go to the server address; unit-tested (`OpenPakRedirectTest`)
- dolphin-emu-nogui fetches the Wii network profile at launch, like the Qt build

## Fork point

- Forked from `openpak/dolphin` v0.2.4 as branch `marina`: firmware-first Wii emulator with
  the OpenPak WFC redirect, launch-time network profile and website sign-in for cloud saves
