# Tugpgp - OpenPGP Key Generation and Yubikey Upload Tool
# Run `just --list` to see available targets

set dotenv-path := ".envrc"

# Use the shared Fedora signing tools only for Windows recipes.
windows_env := if env("WINDOWS_SIGNING_DIR", "") == "" { "" } else {
    'PATH="$WINDOWS_SIGNING_DIR/bin:$PATH" LD_LIBRARY_PATH="$WINDOWS_SIGNING_DIR/lib64${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"'
}

# Default target
default:
    @just --list

# Legacy direct downloads from standalone Windows workflow runs.
[private]
windows-release tag run_id arch="all":
    {{windows_env}} python3 -B packaging/windows/release.py build {{quote(tag)}} --run-id {{quote(run_id)}} --arch {{quote(arch)}}

# Sign manually downloaded Windows artifact ZIP(s) and build NSIS installers on Fedora.
# Usage: just windows-installer /path/to/downloaded-zips [all|x64|arm64]
windows-installer input_dir arch="all":
    {{windows_env}} python3 -B packaging/windows/release.py build-local {{quote(input_dir)}} --arch {{quote(arch)}}

# Build unsigned Windows NSIS test installer(s) locally on Fedora without a signing token.
# Usage: just windows-installer-unsigned /path/to/downloaded-zips [all|x64|arm64]
windows-installer-unsigned input_dir arch="all":
    {{windows_env}} python3 -B packaging/windows/release.py build-local {{quote(input_dir)}} --arch {{quote(arch)}} --skip-sign

# Sign one or more Windows PE files (.exe) on Fedora with the HARICA token.
# Usage: just windows-sign path/to/tugpgp.exe
[positional-arguments]
windows-sign +files:
    {{windows_env}} python3 -B packaging/windows/sign.py "$@"

# Verify Windows checksums, code signatures, and timestamps locally.
# Usage: just windows-verify [local|tag] [all|x64|arm64]
windows-verify tag="local" arch="all":
    {{windows_env}} python3 -B packaging/windows/release.py verify {{quote(tag)}} --arch {{quote(arch)}}

# Legacy API upload for the tag-specific output directory.
[private]
windows-upload tag arch="all":
    python3 -B packaging/windows/release.py upload {{quote(tag)}} --arch {{quote(arch)}}

# Run development server
dev:
    pnpm tauri dev

# Build production app (all formats)
build:
    pnpm tauri build

# Build without bundling (faster for testing)
build-no-bundle:
    pnpm tauri build --no-bundle

# Build only the frontend
build-frontend:
    pnpm build

# Install frontend dependencies
install:
    pnpm install

# Clean build artifacts
clean:
    rm -rf dist
    rm -rf src-tauri/target
    rm -rf node_modules

# Clean only dist directory (package outputs)
clean-dist:
    rm -rf dist

# Clean only Rust build artifacts
clean-rust:
    rm -rf src-tauri/target

# Update version in package.json, src-tauri/tauri.conf.json, and src-tauri/Cargo.toml.
# Usage: just set-version 0.4.3
set-version VERSION:
    #!/usr/bin/env bash
    set -euo pipefail
    VERSION="{{VERSION}}"
    if ! [[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+([-+].*)?$ ]]; then
        echo "Error: '$VERSION' does not look like a semver version" >&2
        exit 1
    fi

    # JSON files: replace the first "version": "..." line.
    for f in package.json src-tauri/tauri.conf.json; do
        awk -v ver="$VERSION" '
            !done && /"version"[[:space:]]*:[[:space:]]*"/ {
                sub(/"version"[[:space:]]*:[[:space:]]*"[^"]*"/, "\"version\": \"" ver "\"")
                done = 1
            }
            { print }
        ' "$f" > "$f.tmp" && mv "$f.tmp" "$f"
    done

    # Cargo.toml: only the first `version = "..."` (the [package] entry).
    awk -v ver="$VERSION" '
        !done && /^version[[:space:]]*=[[:space:]]*"/ {
            sub(/^version[[:space:]]*=[[:space:]]*"[^"]*"/, "version = \"" ver "\"")
            done = 1
        }
        { print }
    ' src-tauri/Cargo.toml > src-tauri/Cargo.toml.tmp && mv src-tauri/Cargo.toml.tmp src-tauri/Cargo.toml

    # Refresh Cargo.lock so the tugpgp entry stays in sync.
    (cd src-tauri && cargo update -p tugpgp >/dev/null 2>&1) || true

    echo "Version set to ${VERSION}"

# Generate app icons from SVG source
icons:
    #!/usr/bin/env bash
    SVG="src/assets/icons/tugpgp-icon.svg"
    ICONS="src-tauri/icons"
    convert -background transparent "$SVG" -resize 32x32 "PNG32:$ICONS/32x32.png"
    convert -background transparent "$SVG" -resize 128x128 "PNG32:$ICONS/128x128.png"
    convert -background transparent "$SVG" -resize 256x256 "PNG32:$ICONS/128x128@2x.png"
    convert -background transparent "$SVG" -resize 512x512 "PNG32:$ICONS/icon.png"
    convert "$ICONS/icon.png" -define icon:auto-resize=256,128,48,32,16 "$ICONS/icon.ico"
    echo "Icons generated in $ICONS/"

# Convert semver prerelease to RPM-compatible version
# 0.3.0-alpha.1 -> 0.3.0~alpha.1 (sorts before 0.3.0)
_rpm-version:
    #!/usr/bin/env bash
    VERSION=$(grep '"version"' src-tauri/tauri.conf.json | head -1 | sed 's/.*: *"\([^"]*\)".*/\1/')
    # Convert - to ~ for proper RPM sorting of prereleases
    echo "${VERSION//-/\~}"

# Convert semver prerelease to DEB-compatible version
# 0.3.0-alpha.1 -> 0.3.0~alpha.1 (sorts before 0.3.0)
_deb-version:
    #!/usr/bin/env bash
    VERSION=$(grep '"version"' src-tauri/tauri.conf.json | head -1 | sed 's/.*: *"\([^"]*\)".*/\1/')
    # Convert - to ~ for proper Debian sorting of prereleases
    echo "${VERSION//-/\~}"

# Build RPM package using Docker
# Usage: just build-rpm [base_image]
# Examples:
#   just build-rpm              # Uses fedora:45 (default)
#   just build-rpm fedora:44
# Note: Version 0.3.0-alpha.1 is converted to 0.3.0~alpha.1 for proper RPM sorting
build-rpm base_image="fedora:45":
    #!/usr/bin/env bash
    set -e
    BASE_IMAGE="{{base_image}}"
    # Extract distro name for output directory (e.g., fedora-45)
    DISTRO_NAME=$(echo "$BASE_IMAGE" | tr ':' '-')
    OUTPUT_DIR="dist/$DISTRO_NAME"

    # Get RPM-compatible version (convert - to ~ for prereleases)
    SEMVER=$(grep '"version"' src-tauri/tauri.conf.json | head -1 | sed 's/.*: *"\([^"]*\)".*/\1/')
    RPM_VERSION="${SEMVER//-/\~}"

    echo "Building RPM for $BASE_IMAGE..."
    echo "Semver: $SEMVER -> RPM version: $RPM_VERSION"
    mkdir -p "$OUTPUT_DIR"

    docker build \
        --build-arg BASE_IMAGE="$BASE_IMAGE" \
        --build-arg PKG_VERSION="$RPM_VERSION" \
        -f Dockerfile.rpm \
        -t "tugpgp-rpm-$DISTRO_NAME" \
        .

    CONTAINER_ID=$(docker create "tugpgp-rpm-$DISTRO_NAME")
    docker cp "$CONTAINER_ID:/app/src-tauri/target/release/bundle/rpm/." "$OUTPUT_DIR/"
    docker rm "$CONTAINER_ID"

    # Rename RPM files to include distro tag
    # e.g., tugpgp-0.4.2-1.x86_64.rpm -> tugpgp-0.4.2-1.fc45.x86_64.rpm
    # Extract distro short name: fedora -> fc, centos -> el, etc.
    distro=$(echo "$BASE_IMAGE" | cut -d: -f1)
    ver=$(echo "$BASE_IMAGE" | cut -d: -f2)
    case "$distro" in
        fedora) distro_tag="fc${ver}" ;;
        centos|rocky|rockylinux|alma|almalinux) distro_tag="el${ver}" ;;
        *) distro_tag="${distro}${ver}" ;;
    esac
    for f in "$OUTPUT_DIR"/*.rpm; do
        [ -f "$f" ] || continue
        basename=$(basename "$f")
        newname=$(echo "$basename" | sed "s/\.\(x86_64\|aarch64\)\.rpm/.${distro_tag}.\1.rpm/")
        if [ "$basename" != "$newname" ]; then
            mv "$f" "$OUTPUT_DIR/$newname"
        fi
    done

    echo ""
    echo "RPM package(s) for $BASE_IMAGE available in $OUTPUT_DIR/"
    ls -la "$OUTPUT_DIR/"*.rpm 2>/dev/null || echo "No RPM files found"

# Build RPM package on AlmaLinux 10 (RHEL 10 family) using Docker.
# A separate target because AlmaLinux needs CRB + EPEL repos enabled
# before -devel and libappindicator packages resolve.
# Usage: just build-almalinux [base_image]
# Examples:
#   just build-almalinux              # Uses almalinux:10 (default)
#   just build-almalinux rockylinux:10
build-almalinux base_image="almalinux:10":
    #!/usr/bin/env bash
    set -e
    BASE_IMAGE="{{base_image}}"
    DISTRO_NAME=$(echo "$BASE_IMAGE" | tr ':' '-')
    OUTPUT_DIR="dist/$DISTRO_NAME"

    SEMVER=$(grep '"version"' src-tauri/tauri.conf.json | head -1 | sed 's/.*: *"\([^"]*\)".*/\1/')
    RPM_VERSION="${SEMVER//-/\~}"

    echo "Building RPM for $BASE_IMAGE..."
    echo "Semver: $SEMVER -> RPM version: $RPM_VERSION"
    mkdir -p "$OUTPUT_DIR"

    docker build \
        --build-arg BASE_IMAGE="$BASE_IMAGE" \
        --build-arg PKG_VERSION="$RPM_VERSION" \
        -f Dockerfile.almalinux \
        -t "tugpgp-rpm-$DISTRO_NAME" \
        .

    CONTAINER_ID=$(docker create "tugpgp-rpm-$DISTRO_NAME")
    docker cp "$CONTAINER_ID:/app/src-tauri/target/release/bundle/rpm/." "$OUTPUT_DIR/"
    docker rm "$CONTAINER_ID"

    # Rename RPM files to include distro tag
    distro=$(echo "$BASE_IMAGE" | cut -d: -f1)
    ver=$(echo "$BASE_IMAGE" | cut -d: -f2)
    case "$distro" in
        fedora) distro_tag="fc${ver}" ;;
        centos|rocky|rockylinux|alma|almalinux) distro_tag="el${ver}" ;;
        *) distro_tag="${distro}${ver}" ;;
    esac
    for f in "$OUTPUT_DIR"/*.rpm; do
        [ -f "$f" ] || continue
        basename=$(basename "$f")
        newname=$(echo "$basename" | sed "s/\.\(x86_64\|aarch64\)\.rpm/.${distro_tag}.\1.rpm/")
        if [ "$basename" != "$newname" ]; then
            mv "$f" "$OUTPUT_DIR/$newname"
        fi
    done

    echo ""
    echo "RPM package(s) for $BASE_IMAGE available in $OUTPUT_DIR/"
    ls -la "$OUTPUT_DIR/"*.rpm 2>/dev/null || echo "No RPM files found"

# Build DEB package using Docker
# Usage: just build-deb [base_image]
# Examples:
#   just build-deb                  # Uses debian:13 (default)
#   just build-deb debian:sid
#   just build-deb ubuntu:25.10
#   just build-deb ubuntu:26.04
# Note: Version 0.3.0-alpha.1 is converted to 0.3.0~alpha.1 for proper Debian sorting
build-deb base_image="debian:13":
    #!/usr/bin/env bash
    set -e
    BASE_IMAGE="{{base_image}}"
    # Extract distro name for output directory (e.g., debian-13, ubuntu-26.04)
    DISTRO_NAME=$(echo "$BASE_IMAGE" | tr ':' '-')
    OUTPUT_DIR="dist/$DISTRO_NAME"

    # Get DEB-compatible version (convert - to ~ for prereleases)
    SEMVER=$(grep '"version"' src-tauri/tauri.conf.json | head -1 | sed 's/.*: *"\([^"]*\)".*/\1/')
    DEB_VERSION="${SEMVER//-/\~}"

    echo "Building DEB for $BASE_IMAGE..."
    echo "Semver: $SEMVER -> DEB version: $DEB_VERSION"
    mkdir -p "$OUTPUT_DIR"

    docker build \
        --build-arg BASE_IMAGE="$BASE_IMAGE" \
        --build-arg PKG_VERSION="$DEB_VERSION" \
        -f Dockerfile.deb \
        -t "tugpgp-deb-$DISTRO_NAME" \
        .

    CONTAINER_ID=$(docker create "tugpgp-deb-$DISTRO_NAME")
    docker cp "$CONTAINER_ID:/app/src-tauri/target/release/bundle/deb/." "$OUTPUT_DIR/"
    docker rm "$CONTAINER_ID"

    # Rename DEB files to include distro name
    # e.g., tugpgp_0.4.2_amd64.deb -> tugpgp_0.4.2_debian13_amd64.deb
    distro_tag=$(echo "$DISTRO_NAME" | tr -d '-')
    for f in "$OUTPUT_DIR"/*.deb; do
        [ -f "$f" ] || continue
        basename=$(basename "$f")
        # Insert distro tag before the arch suffix
        # tugpgp_0.4.2_amd64.deb -> tugpgp_0.4.2_debian13_amd64.deb
        newname=$(echo "$basename" | sed "s/_\(amd64\|arm64\|armhf\)\.deb/_${distro_tag}_\1.deb/")
        if [ "$basename" != "$newname" ]; then
            mv "$f" "$OUTPUT_DIR/$newname"
        fi
    done

    echo ""
    echo "DEB package(s) for $BASE_IMAGE available in $OUTPUT_DIR/"
    ls -la "$OUTPUT_DIR/"*.deb 2>/dev/null || echo "No DEB files found"

# Build Arch Linux package using Docker
build-arch:
    #!/usr/bin/env bash
    set -e
    OUTPUT_DIR="dist/archlinux"

    SEMVER=$(grep '"version"' src-tauri/tauri.conf.json | head -1 | sed 's/.*: *"\([^"]*\)".*/\1/')

    echo "Building Arch Linux package..."
    echo "Version: $SEMVER"
    mkdir -p "$OUTPUT_DIR"

    docker build \
        --build-arg PKG_VERSION="$SEMVER" \
        -f Dockerfile.arch \
        -t "tugpgp-arch" \
        .

    CONTAINER_ID=$(docker create "tugpgp-arch")
    docker cp "$CONTAINER_ID:/build/tugpgp-${SEMVER}-1-x86_64.pkg.tar.zst" "$OUTPUT_DIR/" 2>/dev/null || true
    # Fallback: copy any pkg.tar.zst
    docker cp "$CONTAINER_ID:/build/." "$OUTPUT_DIR/_tmp" 2>/dev/null || true
    find "$OUTPUT_DIR/_tmp" -name '*.pkg.tar.zst' -exec cp {} "$OUTPUT_DIR/" \; 2>/dev/null || true
    rm -rf "$OUTPUT_DIR/_tmp" 2>/dev/null || true
    docker rm "$CONTAINER_ID"

    echo ""
    echo "Arch Linux package available in $OUTPUT_DIR/"
    ls -la "$OUTPUT_DIR/"*.pkg.tar.zst 2>/dev/null || echo "No package files found"

# Build AppImage
build-appimage:
    pnpm tauri build --bundles appimage

# Build all packages for multiple distributions
build-all-rpm:
    just build-rpm fedora:45
    just build-rpm fedora:44
    just build-almalinux almalinux:10

build-all-deb:
    just build-deb debian:13
    just build-deb debian:sid
    just build-deb ubuntu:25.10
    just build-deb ubuntu:26.04

# Collect all built packages into dist/release/ for GitHub upload
collect-release:
    #!/usr/bin/env bash
    set -e
    mkdir -p dist/release
    find dist -maxdepth 2 -name '*.rpm' -o -name '*.deb' -o -name '*.pkg.tar.zst' | while read f; do
        cp "$f" dist/release/
    done
    echo "Release packages collected in dist/release/:"
    ls -la dist/release/

# Sign all packages in dist/release/ with GPG detached signatures
sign:
    #!/usr/bin/env bash
    set -e
    for f in dist/release/*.rpm dist/release/*.deb dist/release/*.pkg.tar.zst; do
        [ -f "$f" ] || continue
        echo "Signing $f ..."
        gpg --armor --detach-sign "$f"
    done
    echo ""
    echo "Signed packages:"
    ls -la dist/release/*.asc 2>/dev/null || echo "No signatures found"

# Lint frontend code
lint:
    pnpm exec eslint src/

# Format frontend code
format:
    pnpm exec prettier --write src/

# Check Rust code
check-rust:
    cd src-tauri && cargo check

# Format Rust code
format-rust:
    cd src-tauri && cargo fmt

# Lint Rust code
lint-rust:
    cd src-tauri && cargo clippy

# Run all checks
check: check-rust lint

# Format all code
format-all: format format-rust

# Show project info
info:
    @echo "Tugpgp - OpenPGP Key Generation and Yubikey Upload Tool"
    @echo ""
    @echo "Frontend: Vue 3 + Vite"
    @echo "Backend: Tauri 2 (Rust)"
    @echo ""
    @echo "Node version: $(node --version)"
    @echo "pnpm version: $(pnpm --version)"
    @echo "Rust version: $(rustc --version)"
    @echo "Cargo version: $(cargo --version)"

# Build macOS DMG (unsigned)
build-dmg:
    pnpm tauri build --bundles dmg

# Build macOS DMG with signing and notarization
# Required environment variables:
#   APPLE_SIGNING_IDENTITY - Certificate identity (e.g., "Developer ID Application: Name (TEAM_ID)")
#   APPLE_ID               - Apple ID email for notarization
#   APPLE_PASSWORD         - App-specific password (generate at appleid.apple.com)
#   APPLE_TEAM_ID          - Your Apple Developer Team ID
#
# Optional (alternative to APPLE_ID/PASSWORD):
#   APPLE_API_KEY          - Path to AuthKey_XXXXX.p8 file
#   APPLE_API_ISSUER       - API issuer ID from App Store Connect
#   APPLE_API_KEY_ID       - API key ID
build-dmg-signed:
    #!/usr/bin/env bash
    set -e

    # Verify required environment variables
    if [ -z "$APPLE_SIGNING_IDENTITY" ]; then
        echo "Error: APPLE_SIGNING_IDENTITY not set"
        echo "Example: export APPLE_SIGNING_IDENTITY='Developer ID Application: Your Name (TEAM_ID)'"
        exit 1
    fi

    if [ -z "$APPLE_TEAM_ID" ]; then
        echo "Error: APPLE_TEAM_ID not set"
        exit 1
    fi

    # Check for either password-based or API key-based notarization
    if [ -z "$APPLE_API_KEY" ]; then
        if [ -z "$APPLE_ID" ] || [ -z "$APPLE_PASSWORD" ]; then
            echo "Error: For notarization, set either:"
            echo "  - APPLE_ID and APPLE_PASSWORD (app-specific password)"
            echo "  - Or APPLE_API_KEY, APPLE_API_ISSUER, and APPLE_API_KEY_ID"
            exit 1
        fi
    fi

    echo "Building signed macOS DMG..."
    echo "Signing identity: $APPLE_SIGNING_IDENTITY"
    echo "Team ID: $APPLE_TEAM_ID"

    pnpm tauri build --bundles dmg

    echo ""
    echo "DMG built and signed. Output in src-tauri/target/release/bundle/dmg/"
    ls -la src-tauri/target/release/bundle/dmg/*.dmg 2>/dev/null || echo "No DMG files found"

# List available build targets
list-targets:
    @echo "RPM targets (Fedora / RHEL family):"
    @echo "  just build-rpm fedora:45       (default)"
    @echo "  just build-rpm fedora:44"
    @echo "  just build-almalinux almalinux:10"
    @echo ""
    @echo "DEB targets (Debian/Ubuntu):"
    @echo "  just build-deb debian:13       (default)"
    @echo "  just build-deb debian:sid"
    @echo "  just build-deb ubuntu:25.10"
    @echo "  just build-deb ubuntu:26.04"
    @echo ""
    @echo "Arch Linux:"
    @echo "  just build-arch"
    @echo ""
    @echo "Windows targets (from Fedora x86_64):"
    @echo "  just windows-installer <input_dir>   (sign downloaded ZIPs + build NSIS)"
    @echo "  just windows-verify                  (verify the signed local build)"
    @echo "  Attach the tested installers in the GitHub Releases web interface."
    @echo ""
    @echo "macOS targets:"
    @echo "  just build-dmg           (unsigned)"
    @echo "  just build-dmg-signed    (signed + notarized, requires Apple Developer credentials)"
