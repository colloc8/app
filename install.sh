#!/bin/bash
set -euo pipefail

APP_NAME="colloc8"
VERSION="1.0.0"
TARBALL="${APP_NAME}-${VERSION}-linux-x86_64.tar.gz"
BASE_URL="https://github.com/colloc8/app/raw/refs/heads/main/colloc8-1.0.0-linux-x86_64.tar.gz"
INSTALL_DIR="$HOME/.local/share/$APP_NAME"
BIN_LINK="$HOME/.local/bin/$APP_NAME"
DESKTOP_FILE="$HOME/.local/share/applications/${APP_NAME}.desktop"
ICON_DIR="$HOME/.local/share/icons/hicolor/512x512/apps"

# --- Architecture check ---
ARCH=$(uname -m)
if [[ "$ARCH" != "x86_64" && "$ARCH" != "amd64" ]]; then
    echo "Unsupported architecture: $ARCH (x86-64 only)" >&2
    exit 1
fi

# --- glibc check (excludes Alpine/musl) ---
if ! ldd --version 2>&1 | grep -q "GNU"; then
    echo "glibc not detected (musl-based distro?)" >&2
    exit 1
fi

# --- Dependencies ---
MISSING=()
for cmd in curl tar; do
    if ! command -v "$cmd" &>/dev/null; then
        MISSING+=("$cmd")
    fi
done

if [[ ${#MISSING[@]} -gt 0 ]]; then
    echo "-- You have a missing software. --"
    echo "The software you need is: ${MISSING[*]}" >&2
    echo "It's easierly fixed. Install them using your app store or via the commandline."
    echo "" >&2
    echo "Install with your package manager on the commandline:" >&2
    echo "" >&2
    echo "  Debian/Ubuntu/Mint:" >&2
    echo "    sudo apt install curl tar" >&2
    echo "" >&2
    echo "  Fedora/RHEL/CentOS:" >&2
    echo "    sudo dnf install curl tar" >&2
    echo "" >&2
    echo "  Arch/Manjaro:" >&2
    echo "    sudo pacman -S curl tar" >&2
    echo "" >&2
    echo "  openSUSE:" >&2
    echo "    sudo zypper install curl tar" >&2
    echo "" >&2
    echo "  Alpine:" >&2
    echo "    sudo apk add curl tar" >&2
    exit 1
fi

# --- Download ---
TMP_DIR=$(mktemp -d)
trap 'rm -rf "$TMP_DIR"' EXIT

echo "Downloading $TARBALL..."
curl -fsSL "$BASE_URL/$TARBALL" -o "$TMP_DIR/$TARBALL"

# --- Verify checksum ---
if curl -fsSL "$BASE_URL/SHA256SUMS" -o "$TMP_DIR/SHA256SUMS" 2>/dev/null; then
    (cd "$TMP_DIR" && grep "$TARBALL" SHA256SUMS | sha256sum -c -) || {
        echo "Checksum verification failed" >&2
        exit 1
    }
    echo "Checksum verified"
fi

# --- Install ---
echo "→ Installing to $INSTALL_DIR..."
rm -rf "$INSTALL_DIR"
mkdir -p "$INSTALL_DIR"
tar -xzf "$TMP_DIR/$TARBALL" -C "$INSTALL_DIR" --strip-components=1

# --- Binary symlink ---
mkdir -p "$HOME/.local/bin"
ln -sf "$INSTALL_DIR/$APP_NAME" "$BIN_LINK"

# --- Desktop entry (app menu) ---
mkdir -p "$(dirname "$DESKTOP_FILE")"
cat > "$DESKTOP_FILE" <<EOF
[Desktop Entry]
Name=$APP_NAME
Exec=$INSTALL_DIR/$APP_NAME
Icon=$APP_NAME
Type=Application
Categories=Utility;
Terminal=false
EOF

# --- Icon ---
mkdir -p "$ICON_DIR"
if [[ -f "$INSTALL_DIR/icon.png" ]]; then
    cp "$INSTALL_DIR/icon.png" "$ICON_DIR/$APP_NAME.png"
fi

# --- Version file (used by in-app updater) ---
echo "$VERSION" > "$INSTALL_DIR/version"

# --- Refresh desktop database ---
if command -v update-desktop-database &>/dev/null; then
    update-desktop-database "$HOME/.local/share/applications" 2>/dev/null || true
fi
if command -v gtk-update-icon-cache &>/dev/null; then
    gtk-update-icon-cache "$ICON_DIR" 2>/dev/null || true
fi

# --- PATH check ---
if ! echo "$PATH" | tr ':' '\n' | grep -q "^$HOME/.local/bin$"; then
    echo ""
    echo "⚠  \$HOME/.local/bin is not in your PATH."
    echo "   Add this to your ~/.bashrc or ~/.profile:"
    echo '     export PATH="$HOME/.local/bin:$PATH"'
    echo ""
    echo "   Then run: source ~/.bashrc"
fi

echo ""
echo "✓ $APP_NAME v$VERSION installed"
echo "  Run:      $APP_NAME"
echo "  Menu:     Search for '$APP_NAME' in your app launcher"
echo "  Uninstall: rm -rf $INSTALL_DIR $BIN_LINK $DESKTOP_FILE"
