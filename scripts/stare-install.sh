#!/bin/sh
# SPDX-FileCopyrightText: 2026 Stare contributors
# SPDX-License-Identifier: GPL-3.0-or-later

# Installs Stare on top of an existing Gaze install.
#
#   scripts/stare-install.sh [install]      for your user: the GNOME Shell
#       extension (it shadows Gaze's copy, which shares its UUID), the app
#       icon and the launcher name.
#   scripts/stare-install.sh uninstall
#   sudo scripts/stare-install.sh system    for the whole machine: the
#       extension for every user and the GDM login screen, and Gaze's
#       simultaneous mode so a typed password and the face scan race each
#       other in terminals (sudo, su).
#   sudo scripts/stare-install.sh system-uninstall
set -eu

repo=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
uuid=gaze@gundulabs.com
gnome_files="extension.js metadata.json prefs.js"
# Left by earlier Stare versions, which drew an island over the screen.
old_gnome_files="island.js islandDrawing.js"
old_pam_profiles="stare-island-begin stare-island-fail stare-island-done"

system_extension=/usr/share/gnome-shell/extensions/$uuid
backup=/var/lib/stare/gaze-extension
old_helper=/usr/local/libexec/stare-island-pam
old_bus_policy=/etc/dbus-1/system.d/io.github.stare.Island.conf
pam_configs=/usr/share/pam-configs
common_auth=/etc/pam.d/common-auth
# Set when the system install moved Gaze from sequential to simultaneous mode.
switched_mode=/var/lib/stare/switched-to-simultaneous

is_stare_extension() { grep -qs '"name": "Stare"' "$1/metadata.json"; }

copy_extension() {
    mkdir -p "$1"
    for file in $gnome_files; do
        install -m 0644 "$repo/integrations/gnome-shell/$file" "$1/$file"
    done
    for file in $old_gnome_files; do rm -f "$1/$file"; done
}

user_install() {
    data=${XDG_DATA_HOME:-$HOME/.local/share}
    extension=$data/gnome-shell/extensions/$uuid
    icon=$data/icons/hicolor/scalable/apps/com.gundulabs.Gaze.svg
    launcher=$data/applications/com.gundulabs.Gaze.desktop

    case $1 in
    install)
        if ! gsettings list-schemas 2>/dev/null | grep -qx org.gnome.shell.extensions.gaze; then
            echo "Gaze's GNOME extension is not installed. Install Gaze first: https://gaze.gundulabs.com/guide/installation" >&2
            exit 1
        fi
        if [ -e "$extension" ] && ! is_stare_extension "$extension"; then
            echo "$extension exists and is not Stare. Move it away, then run this again." >&2
            exit 1
        fi
        copy_extension "$extension"
        mkdir -p "$(dirname "$icon")"
        install -m 0644 "$repo/packaging/gui/com.gundulabs.Gaze.svg" "$icon"
        if command -v gaze-gui >/dev/null 2>&1; then
            mkdir -p "$(dirname "$launcher")"
            install -m 0644 "$repo/packaging/gui/com.gundulabs.Gaze.desktop" "$launcher"
        fi
        echo "Stare is installed for $(id -un). Log out and back in to load it."
        ;;
    uninstall)
        if [ -e "$extension" ]; then
            if ! is_stare_extension "$extension"; then
                echo "$extension is not Stare; leaving it alone." >&2
                exit 1
            fi
            rm -r "$extension"
        fi
        if grep -qs 'Stare app icon' "$icon"; then rm "$icon"; fi
        if grep -qs '^Name=Stare$' "$launcher"; then rm "$launcher"; fi
        echo "Stare is removed. Log out and back in to return to Gaze's own extension."
        ;;
    esac
}

require_root() {
    if [ "$(id -u)" -ne 0 ]; then
        echo "This needs root: sudo $0 $1" >&2
        exit 1
    fi
}

# Takes out the terminal island hooks an earlier Stare version added.
remove_old_island_hooks() {
    for profile in $old_pam_profiles; do rm -f "$pam_configs/$profile"; done
    rm -f "$old_helper" "$old_bus_policy"
}

system_install() {
    require_root system
    if [ ! -f "$system_extension/metadata.json" ]; then
        echo "Gaze's GNOME extension is not installed in $system_extension. Install gaze-gnome-extension first." >&2
        exit 1
    fi
    if ! command -v pam-auth-update >/dev/null 2>&1; then
        echo "pam-auth-update is missing: simultaneous mode needs Debian or Ubuntu's PAM tooling." >&2
        exit 1
    fi

    # Keep Gaze's own extension so system-uninstall can put it back.
    if ! is_stare_extension "$system_extension"; then
        rm -rf "$backup"
        mkdir -p "$backup"
        cp -a "$system_extension/." "$backup/"
        for file in $old_gnome_files; do rm -f "$backup/$file"; done
    fi
    copy_extension "$system_extension"

    # Face and password at the same time in terminals too: whichever finishes
    # first wins. Gaze's own simultaneous profile; only replaces sequential.
    pam_changes="--remove $old_pam_profiles"
    if grep -qs 'pam_gaze.so[[:space:]]*$' "$common_auth"; then
        pam_changes="$pam_changes --enable gaze-simultaneous --disable gaze"
        mkdir -p "$(dirname "$switched_mode")"
        touch "$switched_mode"
    fi
    # pam-auth-update refuses, and changes nothing, if common-auth was edited by hand.
    DEBIAN_FRONTEND=noninteractive pam-auth-update $pam_changes || true
    remove_old_island_hooks
    if ! grep -qs 'pam_gaze.so simultaneous' "$common_auth"; then
        echo "pam-auth-update did not switch $common_auth to simultaneous mode, so sudo still asks for your face first." >&2
        echo "The rest of Stare is installed. Run 'sudo pam-auth-update' to see why." >&2
    fi

    # The system copy now serves every session; a per-user copy would shadow it.
    if [ -n "${SUDO_USER:-}" ] && [ "$SUDO_USER" != root ]; then
        home=$(getent passwd "$SUDO_USER" | cut -d: -f6)
        user_extension=$home/.local/share/gnome-shell/extensions/$uuid
        if is_stare_extension "$user_extension"; then rm -r "$user_extension"; fi
    fi

    echo "Stare is installed for every user and the login screen."
    echo "Face and password now work at the same time everywhere: whichever is first unlocks."
    echo "Log out and back in (or reboot for the login screen) to load it."
}

system_uninstall() {
    require_root system-uninstall
    if command -v pam-auth-update >/dev/null 2>&1; then
        pam_changes="--remove $old_pam_profiles"
        if [ -e "$switched_mode" ]; then
            pam_changes="$pam_changes --enable gaze --disable gaze-simultaneous"
        fi
        DEBIAN_FRONTEND=noninteractive pam-auth-update $pam_changes || true
    fi
    rm -f "$switched_mode"
    remove_old_island_hooks
    if grep -qs stare-island-pam "$common_auth"; then
        echo "$common_auth still runs stare-island-pam; run 'sudo pam-auth-update' to clean it up." >&2
        echo "Those lines are optional, so authentication keeps working without the helper." >&2
    fi

    if [ -f "$backup/metadata.json" ] && is_stare_extension "$system_extension"; then
        for file in $gnome_files $old_gnome_files; do rm -f "$system_extension/$file"; done
        cp -a "$backup/." "$system_extension/"
        rm -rf "$backup"
    fi
    echo "Stare is removed from the system. Log out and back in to return to Gaze."
}

case ${1:-install} in
install | uninstall) user_install "${1:-install}" ;;
system) system_install ;;
system-uninstall) system_uninstall ;;
*)
    echo "usage: $0 [install|uninstall|system|system-uninstall]" >&2
    exit 2
    ;;
esac
