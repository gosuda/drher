#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${ROOT_DIR}"

VERSION="$(tr -d '[:space:]' < VERSION)"
if [[ -z "${VERSION}" ]]; then
  echo "release: empty VERSION" >&2
  exit 1
fi

LOGOS_BIN="${DRHER_LOGOS:-${LOGOS_ROOT:+${LOGOS_ROOT}/bin/logos}}"
if [[ -z "${LOGOS_BIN}" ]]; then
  LOGOS_BIN="$(command -v logos)"
fi

OUT_DIR="${RELEASE_OUT_DIR:-${ROOT_DIR}/dist}"
rm -rf "${OUT_DIR}"
mkdir -p "${OUT_DIR}"

SMOKE_ONLY=0
if [[ "${1:-}" == "--smoke" ]]; then
  SMOKE_ONLY=1
fi

if [[ "${SMOKE_ONLY}" == "1" ]]; then
  TARGETS=(
    "linux/amd64"
    "linux/386"
    "darwin/arm64"
    "windows/amd64"
    "freebsd/amd64"
  )
else
  TARGETS=(
    "linux/amd64"
    "linux/arm64"
    "linux/riscv64"
    "linux/ppc64le"
    "linux/s390x"
    "linux/loong64"
    "linux/386"
    "linux/arm"
    "darwin/amd64"
    "darwin/arm64"
    "windows/amd64"
    "windows/arm64"
    "windows/386"
    "freebsd/amd64"
    "freebsd/arm64"
    "freebsd/386"
    "freebsd/arm"
    "openbsd/amd64"
    "openbsd/arm64"
    "openbsd/riscv64"
    "netbsd/amd64"
    "netbsd/arm64"
  )
fi

BUILD_JOBS="${RELEASE_BUILD_JOBS:-4}"

for target in "${TARGETS[@]}"; do
  goos="${target%/*}"
  goarch="${target#*/}"
  pkg_name="drher-${VERSION}-${goos}-${goarch}"
  stage_dir="${OUT_DIR}/${pkg_name}"
  mkdir -p "${stage_dir}"

  ext=""
  if [[ "${goos}" == "windows" ]]; then
    ext=".exe"
  fi

  echo "==> Building ${pkg_name} (${goos}/${goarch}, CGO_ENABLED=0)"
  env GOOS="${goos}" GOARCH="${goarch}" CGO_ENABLED=0 \
    "${LOGOS_BIN}" build -p "${BUILD_JOBS}" -trimpath -ldflags="-s -w" \
    -o "${stage_dir}/drher${ext}" ./cmd/drher

  if [[ "${goos}" == "linux" ]]; then
    env GOOS="${goos}" GOARCH="${goarch}" CGO_ENABLED=0 \
      "${LOGOS_BIN}" build -p "${BUILD_JOBS}" -trimpath -ldflags="-s -w" \
      -o "${stage_dir}/drher-gui" ./cmd/drher-gui
  fi

  cp README.md VERSION "${stage_dir}/"
  if [[ -f LICENSE ]]; then
    cp LICENSE "${stage_dir}/"
  fi

  if [[ "${goos}" == "windows" ]]; then
    (
      cd "${OUT_DIR}"
      python3 - "${pkg_name}" "${pkg_name}.zip" << 'PY'
import os, sys, zipfile
src_dir, zip_name = sys.argv[1], sys.argv[2]
with zipfile.ZipFile(zip_name, "w", compression=zipfile.ZIP_DEFLATED) as zf:
    for root, _, files in os.walk(src_dir):
        for f in sorted(files):
            full = os.path.join(root, f)
            zf.write(full, os.path.relpath(full, "."))
PY
    )
  else
    tar -C "${OUT_DIR}" -czf "${OUT_DIR}/${pkg_name}.tar.gz" "${pkg_name}"
  fi
  rm -rf "${stage_dir}"
  if [[ "${RELEASE_CLEAN_CACHE:-0}" == "1" && -n "${GOCACHE:-}" ]]; then
    rm -rf "${GOCACHE:?}"/*
  fi
done

WEB_PKG="drher-${VERSION}-web-any"
WEB_STAGE="${OUT_DIR}/${WEB_PKG}"
mkdir -p "${WEB_STAGE}/web"
cp web/index.html web/styles.css web/app.js web/wire_studio.js "${WEB_STAGE}/web/"
cp README.md VERSION "${WEB_STAGE}/"
if [[ -f LICENSE ]]; then
  cp LICENSE "${WEB_STAGE}/"
fi
tar -C "${OUT_DIR}" -czf "${OUT_DIR}/${WEB_PKG}.tar.gz" "${WEB_PKG}"
rm -rf "${WEB_STAGE}"

(
  cd "${OUT_DIR}"
  sha256sum drher-"${VERSION}"-* > SHA256SUMS
)

cat > "${OUT_DIR}/RELEASE_NOTES.md" <<EOF
## drher v${VERSION}

Pure-LoGOs (\`cgo = "forbid"\`, zero \`net/http\`) terminal session multiplexer, interactive TUI studio, native Linux Wayland desktop studio (\`drher-gui\`), cross-platform SSH multiplexer client (\`drher -m [user@]host[:port]\`), and standalone Web Workspace & v1 Wire Inspector.

### Platform × Architecture Artifacts

- **Linux (\`drher\` Host daemon + TUI + CLI & \`drher-gui\` Wayland Studio)**: \`amd64\`, \`arm64\`, \`riscv64\`, \`ppc64le\`, \`s390x\`, \`loong64\`, \`386\`, \`arm\` (\`.tar.gz\`)
- **macOS / Darwin (\`drher\` CLI & remote SSH multiplexer client)**: \`amd64\`, \`arm64\` (\`.tar.gz\`)
- **Windows (\`drher.exe\` CLI & remote SSH multiplexer client)**: \`amd64\`, \`arm64\`, \`386\` (\`.zip\`)
- **FreeBSD (\`drher\` CLI & remote SSH multiplexer client)**: \`amd64\`, \`arm64\`, \`386\`, \`arm\` (\`.tar.gz\`)
- **OpenBSD (\`drher\` CLI & remote SSH multiplexer client)**: \`amd64\`, \`arm64\`, \`riscv64\` (\`.tar.gz\`)
- **NetBSD (\`drher\` CLI & remote SSH multiplexer client)**: \`amd64\`, \`arm64\` (\`.tar.gz\`)
- **Web Workspace & v1 Wire Studio**: \`drher-${VERSION}-web-any.tar.gz\`
- **Checksums**: \`SHA256SUMS\`
EOF

echo "==> Packaged artifacts in ${OUT_DIR}:"
ls -lh "${OUT_DIR}"
