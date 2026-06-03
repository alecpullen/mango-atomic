#!/usr/bin/env bash
# files/scripts/build-noctalia.sh
#
# Noctalia is not a compiled binary; it is a Quickshell QML configuration.
# Its own packaging simply drops the source tree into a share directory and
# points Quickshell's `qs` binary at it. We replicate that:
#   - clone the QML tree (pinned) into /usr/share/noctalia-shell  (read-only)
#   - install a /usr/bin/noctalia-shell launcher that runs `qs` against it
#
# Quickshell itself and Noctalia's runtime tools (cliphist, ddcutil, etc.) are
# installed as RPMs via recipe.yml, so they are already on PATH at runtime and
# no Nix-style binary wrapping is needed. Noctalia writes its own settings to
# ~/.config at runtime, which stays writable on an atomic system.

set -euo pipefail

NOCTALIA_TAG="v4.7.7"   # bump to upgrade Noctalia
DEST="/usr/share/noctalia-shell"

# git is build-only here; install it, use it, remove it.
dnf install -y git
git clone --depth 1 --branch "$NOCTALIA_TAG" \
  https://github.com/noctalia-dev/noctalia-shell.git "$DEST"
rm -rf "$DEST/.git"   # don't ship VCS metadata in the image
dnf remove -y git
dnf clean all

# Launcher. `qs -p <shell.qml>` runs Quickshell against an explicit shell file.
install -Dm0755 /dev/stdin /usr/bin/noctalia-shell <<'EOF'
#!/usr/bin/env bash
# Launch the Noctalia shell (Quickshell QML shipped read-only in /usr/share).
export QS_CONFIG_PATH="${QS_CONFIG_PATH:-/usr/share/noctalia-shell}"
exec qs -p /usr/share/noctalia-shell/shell.qml "$@"
EOF

echo "==> Noctalia ${NOCTALIA_TAG} installed at ${DEST}"
echo "    Launch with: noctalia-shell   (add 'exec-once=noctalia-shell' to mango)"
