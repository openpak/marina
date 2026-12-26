#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 tobagin
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Packages a self-contained, portable Linux (x86_64 or aarch64) Marina bundle from a
# `DESTDIR=... cmake --install` staging directory:
#   - Moves Data/Sys into usr/bin/Sys (real directory, no broken runner symlinks)
#   - Bundles non-base-ABI shared libraries + Qt6 plugins (XCB + Wayland) with $ORIGIN RPATHs + qt.conf
#   - Audits every binary and plugin for unresolved deps, broken symlinks, and Mesa/DRI XCB leaks
#   - Produces dolphin-openpak-<tag>-linux-<arch>.tar.gz, .sha256, and .manifest.json
set -euo pipefail

if [ "$#" -lt 5 ]; then
  echo "Usage: $0 <staging_dir> <out_dir> <tag> <commit_sha> <version> [arch] [repo_root]" >&2
  exit 2
fi

STAGING="$(realpath "$1")"
OUT_DIR="$(realpath -m "$2")"
TAG="$3"
COMMIT_SHA="$4"
VERSION="$5"
ARCH="${6:-$(uname -m)}"
REPO_ROOT="$(realpath "${7:-$(pwd)}")"

mkdir -p "$OUT_DIR"

DOLPHIN_BIN="$STAGING/usr/bin/dolphin-emu"
if [ ! -x "$DOLPHIN_BIN" ]; then
  echo "ERROR: expected executable at $DOLPHIN_BIN" >&2
  exit 1
fi

# 1. Hygiene: ensure no test binaries or proprietary game/firmware files are staged
rm -rf "$STAGING/usr/bin/Tests" "$STAGING/Tests"
BAD_FILES=$(find "$STAGING" -type f \( -iname '*.wad' -o -iname '*.wbfs' -o -iname '*.rvz' -o -iname 'nand.bin' -o -iname 'keys.bin' \) || true)
if [ -n "$BAD_FILES" ]; then
  echo "ERROR: forbidden game/firmware file(s) found in staging:" >&2
  echo "$BAD_FILES" >&2
  exit 1
fi

# 2. Ensure Sys/ lives beside usr/bin/dolphin-emu (FileUtil::CreateSysDirectoryPath checks
# GetExeDirectory() + "/Sys/" first) as a real directory with no absolute symlinks, and include licenses.
if [ -d "$STAGING/usr/share/dolphin-emu/Sys" ] && [ ! -L "$STAGING/usr/share/dolphin-emu/Sys" ]; then
  rm -rf "$STAGING/usr/bin/Sys"
  mv "$STAGING/usr/share/dolphin-emu/Sys" "$STAGING/usr/bin/Sys"
  ln -s "../../bin/Sys" "$STAGING/usr/share/dolphin-emu/Sys"
elif [ -d "$REPO_ROOT/Data/Sys" ] && [ ! -d "$STAGING/usr/bin/Sys" ]; then
  cp -aL "$REPO_ROOT/Data/Sys" "$STAGING/usr/bin/Sys"
fi

if [ ! -d "$STAGING/usr/bin/Sys" ] || [ -z "$(ls -A "$STAGING/usr/bin/Sys")" ]; then
  echo "ERROR: missing or empty Sys directory at $STAGING/usr/bin/Sys" >&2
  exit 1
fi

[ -f "$REPO_ROOT/COPYING" ] && cp -L "$REPO_ROOT/COPYING" "$STAGING/COPYING"
[ -d "$REPO_ROOT/LICENSES" ] && rm -rf "$STAGING/LICENSES" && cp -aL "$REPO_ROOT/LICENSES" "$STAGING/LICENSES"

# 3. Bundle Qt6 plugins (platforms, Wayland/XCB integrations, imageformats, iconengines, tls, input contexts)
mkdir -p "$STAGING/usr/lib" "$STAGING/usr/plugins"
QT_PLUGINS_DIR=""
for qm in qmake6 /usr/lib/qt6/bin/qmake; do
  if command -v "$qm" >/dev/null 2>&1; then
    QT_PLUGINS_DIR=$("$qm" -query QT_INSTALL_PLUGINS 2>/dev/null || true)
    [ -n "$QT_PLUGINS_DIR" ] && [ -d "$QT_PLUGINS_DIR" ] && break
  fi
done
if [ -z "$QT_PLUGINS_DIR" ] || [ ! -d "$QT_PLUGINS_DIR" ]; then
  for cand in "/usr/lib/${ARCH}-linux-gnu/qt6/plugins" /usr/lib/x86_64-linux-gnu/qt6/plugins /usr/lib/aarch64-linux-gnu/qt6/plugins /usr/lib/qt6/plugins; do
    if [ -d "$cand" ]; then
      QT_PLUGINS_DIR="$cand"
      break
    fi
  done
fi

if [ -n "$QT_PLUGINS_DIR" ] && [ -d "$QT_PLUGINS_DIR" ]; then
  for sub in platforms xcbglintegrations wayland-decoration-client wayland-graphics-integration-client wayland-shell-integration imageformats iconengines tls platforminputcontexts; do
    if [ -d "$QT_PLUGINS_DIR/$sub" ]; then
      mkdir -p "$STAGING/usr/plugins/$sub"
      cp -a "$QT_PLUGINS_DIR/$sub/"*.so "$STAGING/usr/plugins/$sub/" 2>/dev/null || true
    fi
  done
else
  echo "ERROR: could not locate Qt6 plugins directory" >&2
  exit 1
fi

if [ ! -f "$STAGING/usr/plugins/platforms/libqxcb.so" ]; then
  echo "ERROR: Qt6 XCB platform plugin missing from bundle" >&2
  exit 1
fi

cat > "$STAGING/usr/bin/qt.conf" <<'QTCONF'
[Paths]
Prefix = ..
Libraries = lib
Plugins = plugins
QTCONF

# 4. Recursively bundle non-base-ABI shared libraries (AppImage core-ABI excludelist)
is_excluded_lib() {
  case "$1" in
    linux-vdso.so*|ld-linux-*.so*|libc.so*|libm.so*|libdl.so*|libpthread.so*|librt.so*|libresolv.so*|libutil.so*|libanl.so*|libnsl.so*|libcrypt.so*|\
    libstdc++.so*|libgcc_s.so*|\
    libGL.so*|libGLX.so*|libGLdispatch.so*|libEGL.so*|libOpenGL.so*|libvulkan.so*|libdrm.so*|libdrm_*.so*|libgbm.so*|\
    libX11.so*|libX11-xcb.so*|libXau.so*|libXdmcp.so*|libXext.so*|\
    libxcb.so*|libxcb-dri2.so*|libxcb-dri3.so*|libxcb-glx.so*|libxcb-present.so*|libxcb-randr.so*|libxcb-shm.so*|libxcb-sync.so*|libxcb-xfixes.so*|libxshmfence.so*|\
    libwayland-client.so*|libwayland-egl.so*|libwayland-server.so*|\
    libasound.so*|libudev.so*|libdbus-1.so*|libfontconfig.so*|libfreetype.so*|libexpat.so*|libuuid.so*|libz.so*|libzstd.so*|libelf.so*|libgmp.so*|libgpg-error.so*)
      return 0
      ;;
    *)
      return 1
      ;;
  esac
}

copy_deps() {
  local target="$1"
  ldd "$target" 2>/dev/null | awk '/=> \// {print $1, $3}' | while read -r soname path; do
    [ -f "$path" ] || continue
    if is_excluded_lib "$soname"; then
      continue
    fi
    if [ ! -e "$STAGING/usr/lib/$soname" ]; then
      cp -L "$path" "$STAGING/usr/lib/$soname"
      chmod 0755 "$STAGING/usr/lib/$soname"
    fi
  done
}

# Fixed-point closure over all ELF binaries in usr/bin + Qt plugins + copied libs
for bin in "$STAGING/usr/bin/"*; do
  [ -f "$bin" ] && [ -x "$bin" ] || continue
  readelf -h "$bin" >/dev/null 2>&1 || continue
  copy_deps "$bin"
done
find "$STAGING/usr/plugins" -type f -name '*.so' | while read -r p; do copy_deps "$p"; done
for _pass in 1 2 3 4 5 6; do
  before=$(ls -1 "$STAGING/usr/lib" | wc -l)
  find "$STAGING/usr/lib" -maxdepth 1 -type f -name '*.so*' | while read -r lib; do copy_deps "$lib"; done
  after=$(ls -1 "$STAGING/usr/lib" | wc -l)
  [ "$before" = "$after" ] && break
done

# Hygiene: ensure Mesa/DRI-shared XCB libraries are never bundled (stale Ubuntu 24.04
# libxcb-dri3 breaks modern host Mesa RADV/ANV Vulkan ICD loading on Arch/SteamOS).
for mesa_shared in libxcb-dri3.so libxcb-glx.so libxcb-present.so libxcb-sync.so libxcb-xfixes.so libxcb-randr.so libxcb-shm.so; do
  if compgen -G "$STAGING/usr/lib/${mesa_shared}*" >/dev/null; then
    echo "ERROR: Mesa-shared library must not be bundled: $mesa_shared" >&2
    exit 1
  fi
done

# 5. Patch RPATHs to $ORIGIN-relative paths so bundle runs from any extracted folder
for bin in "$STAGING/usr/bin/"*; do
  [ -f "$bin" ] && [ -x "$bin" ] || continue
  readelf -h "$bin" >/dev/null 2>&1 || continue
  patchelf --set-rpath '$ORIGIN/../lib' "$bin"
done
find "$STAGING/usr/lib" -maxdepth 1 -type f -name '*.so*' -exec patchelf --set-rpath '$ORIGIN' {} +
find "$STAGING/usr/plugins" -type f -name '*.so' -exec patchelf --set-rpath '$ORIGIN/../../lib' {} +

# 6. Audit: no broken symlinks and no unresolved shared libraries
BROKEN_LINKS=$(find "$STAGING" -xtype l || true)
if [ -n "$BROKEN_LINKS" ]; then
  echo "ERROR: broken symlink(s) found in staging:" >&2
  echo "$BROKEN_LINKS" >&2
  exit 1
fi

audit_elf() {
  local target="$1"
  local missing
  missing=$(ldd "$target" 2>&1 | grep 'not found' || true)
  if [ -n "$missing" ]; then
    echo "ERROR: unresolved shared library in $target:" >&2
    echo "$missing" >&2
    exit 1
  fi
  local unbundled
  unbundled=$(readelf -d "$target" 2>/dev/null | awk -F'[][]' '/\(NEEDED\)/ {print $2}' | while read -r soname; do
    [ -n "$soname" ] || continue
    if is_excluded_lib "$soname"; then
      continue
    fi
    if [ ! -e "$STAGING/usr/lib/$soname" ]; then
      echo "  $soname"
    fi
  done)
  if [ -n "$unbundled" ]; then
    echo "ERROR: non-excluded direct dependency missing from usr/lib in $target:" >&2
    echo "$unbundled" >&2
    exit 1
  fi
}

for bin in "$STAGING/usr/bin/"*; do
  [ -f "$bin" ] && [ -x "$bin" ] || continue
  readelf -h "$bin" >/dev/null 2>&1 || continue
  audit_elf "$bin"
done
while IFS= read -r lib; do
  audit_elf "$lib"
done < <(find "$STAGING/usr/lib" -maxdepth 1 -type f -name '*.so*')
while IFS= read -r p; do
  audit_elf "$p"
done < <(find "$STAGING/usr/plugins" -type f -name '*.so')

# 7. Provide top-level launcher wrappers with cross-distro TLS CA bundle fallback
write_wrapper() {
  local name="$1"
  local target="$2"
  cat > "$STAGING/$name" <<WRAPPER
#!/usr/bin/env sh
set -eu
DIR="\$(CDPATH= cd -- "\$(dirname -- "\$0")" && pwd)"
if [ -z "\${SSL_CERT_FILE:-}" ]; then
  for ca in /etc/ssl/certs/ca-certificates.crt /etc/pki/tls/certs/ca-bundle.crt /etc/ssl/ca-bundle.pem /etc/ssl/cert.pem; do
    if [ -r "\$ca" ]; then
      export SSL_CERT_FILE="\$ca"
      export CURL_CA_BUNDLE="\${CURL_CA_BUNDLE:-\$ca}"
      break
    fi
  done
fi
exec "\$DIR/usr/bin/$target" "\$@"
WRAPPER
  chmod 0755 "$STAGING/$name"
}

write_wrapper marina dolphin-emu
write_wrapper dolphin-emu dolphin-emu
if [ -x "$STAGING/usr/bin/dolphin-tool" ]; then
  write_wrapper dolphin-tool dolphin-tool
fi

# 8. Create compressed tarball, SHA-256 checksum file, and build manifest JSON
ASSET="dolphin-openpak-${TAG}-linux-${ARCH}.tar.gz"
SHA_FILE="dolphin-openpak-${TAG}-linux-${ARCH}.sha256"
MANIFEST_FILE="dolphin-openpak-${TAG}-linux-${ARCH}.manifest.json"

tar -C "$STAGING" -czf "$OUT_DIR/$ASSET" .
(cd "$OUT_DIR" && sha256sum "$ASSET" > "$SHA_FILE")

ASSET_SHA=$(awk '{print $1}' "$OUT_DIR/$SHA_FILE")
ASSET_SIZE=$(stat -c%s "$OUT_DIR/$ASSET")
GLIBC_VER=$(ldd --version | sed -n '1p')
CXX_VER=$(c++ --version 2>/dev/null | sed -n '1p' || echo "unknown")
CMAKE_VER=$(cmake --version 2>/dev/null | sed -n '1p' || echo "unknown")
QT_VER=$(qmake6 -query QT_VERSION 2>/dev/null || /usr/lib/qt6/bin/qmake -query QT_VERSION 2>/dev/null || echo "unknown")
OS_PRETTY=$(awk -F= '/^PRETTY_NAME=/{gsub(/"/,"",$2); print $2}' /etc/os-release 2>/dev/null || uname -sr)
LIB_COUNT=$(find "$STAGING/usr/lib" -maxdepth 1 -type f -name '*.so*' | wc -l)

python3 - "$OUT_DIR/$MANIFEST_FILE" "$ARCH" "$TAG" "$VERSION" "$COMMIT_SHA" "$ASSET" "$ASSET_SHA" "$ASSET_SIZE" "$OS_PRETTY" "$GLIBC_VER" "$CXX_VER" "$CMAKE_VER" "$QT_VER" "$LIB_COUNT" <<'PY'
import json, sys, time
out, arch, tag, ver, sha, asset, asha, asize, os_name, glibc, cxx, cmk, qt, libs = sys.argv[1:]
manifest = {
    "generated_utc": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
    "project": "openpak/marina",
    "platform": f"linux-{arch}",
    "tag": tag,
    "version": ver,
    "git_commit": sha,
    "artifact": asset,
    "sha256": asha,
    "size_bytes": int(asize),
    "build_environment": {
        "os": os_name,
        "glibc": glibc,
        "compiler": cxx,
        "cmake": cmk,
        "qt6": qt,
    },
    "bundled_shared_libraries": int(libs),
    "binaries": ["marina", "dolphin-emu", "usr/bin/dolphin-emu"],
}
with open(out, "w") as f:
    json.dump(manifest, f, indent=2)
    f.write("\n")
PY

echo "Packaged $OUT_DIR/$ASSET ($ASSET_SIZE bytes, sha256=$ASSET_SHA, bundled_libs=$LIB_COUNT)"
