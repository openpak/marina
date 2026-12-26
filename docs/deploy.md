# Deploy: marina

## Downloads

Tagged releases (`v*.*.*`) and rolling `nightly` pre-releases are published at
https://github.com/openpak/marina/releases.

### Linux portable bundle

The Linux x86_64 release tarball (`dolphin-openpak-<tag>-linux-x86_64.tar.gz`) is
packaged by `scripts/marina/bundle-linux.sh` as a self-contained portable bundle
(Ubuntu 24.04 / glibc 2.39 baseline):

- Bundled non-base-ABI shared libraries (Qt 6, FFmpeg, OpenSSL, etc.) and Qt 6
  XCB/Wayland plugins with `$ORIGIN` RPATHs and `qt.conf`, so it runs across
  Ubuntu, Debian, Fedora, Arch, and SteamOS without distro-locked SONAMEs.
- Static bundled `mbedtls` and `miniupnpc` (`-DUSE_SYSTEM_MBEDTLS=OFF -DUSE_SYSTEM_MINIUPNPC=OFF`)
  and `-DENABLE_LLVM=OFF` so the release does not depend on `libLLVM`.
- Real `Sys/` data directory beside `usr/bin/dolphin-emu` (no build-host symlinks).
- Extract anywhere and launch `./marina` (or `./dolphin-emu`). Each tarball ships
  with a `.sha256` checksum and `.manifest.json`.

## Build from source

Follow the upstream Dolphin build pages for your OS (Windows, Linux, macOS)
linked from [Readme.md](../Readme.md), and pull submodules first:

```sh
git submodule update --init --recursive
cmake -B build -G Ninja -DCMAKE_BUILD_TYPE=Release
cmake --build build
```

OpenPak-specific notes:

- The OpenPak account and cloud-save code lives in the `Externals/openpak-client`
  submodule, which is currently in a private repository, so outside builders
  cannot fetch it yet.
- On a 12 GB machine `-j16` was OOM-killed and `-j8` completed.
- Android uses the Gradle project in `Source/Android`.

## Wii NAND dump

You must supply your own Wii NAND dump (made with BootMii on your own
console, with its keys) and your own games. Import the dump with Tools >
Import BootMii NAND Backup. OpenPak provides no firmware, keys, NAND contents
or games and never will.
