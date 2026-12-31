#!/usr/bin/env bash
# Adds AirPlay 2 speakers (HomePod, Apple TV, Sonos…) to PipeWire as outputs.
#
# PipeWire's own AirPlay module speaks AirPlay 1 only, which current HomePod
# firmware refuses, so this builds pw-airplay instead. It is pinned to a
# commit that was read and test-built; review the changes before moving it.
# Safe to run again.
set -euo pipefail

REPO=https://github.com/superlemon57/pw-airplay.git
COMMIT=af3f63d
SRC="${XDG_DATA_HOME:-$HOME/.local/share}/pw-airplay-src"

step() { printf '\n\033[1m==> %s\033[0m\n' "$*"; }

# The Sound menu opens this in a terminal that closes when the script ends.
if [[ "${1:-}" == "--pause" ]]; then
    trap 'printf "\nPress Enter to close. "; read -r _' EXIT
fi

if [[ "$EUID" -eq 0 ]]; then
    echo "Run this as your user. It asks for sudo when it needs it." >&2
    exit 1
fi

step "Packages"
# Only what is missing: naming installed packages could upgrade some of them
# on their own.
mapfile -t missing < <(pacman -T python git gcc make pkgconf autoconf automake libtool \
    gettext gperf bison flex confuse libwebsockets libplist json-c libevent \
    libsodium libunistring libgcrypt gnutls avahi alsa-lib curl libxml2 sqlite \
    ffmpeg libpipewire || true)
if [[ ${#missing[@]} -gt 0 ]]; then
    sudo pacman -S --needed "${missing[@]}"
else
    echo "All installed."
fi
sudo systemctl enable --now avahi-daemon.service

step "Source"
if [[ ! -d "$SRC/.git" ]]; then
    git clone --quiet "$REPO" "$SRC"
fi
git -C "$SRC" cat-file -e "$COMMIT^{commit}" 2>/dev/null || git -C "$SRC" fetch --quiet origin
git -C "$SRC" checkout --quiet --detach "$COMMIT"
echo "pw-airplay $COMMIT in $SRC"

step "Build"
"$SRC/install.sh"

step "Clock service"
sudo "$SRC/install-system.sh"

# Upstream only knows firewalld. Speakers send clock packets to 319 and 320,
# and volume and play/pause to 3689. Private addresses only, because the
# machine may also have a public IPv6 address.
if command -v ufw >/dev/null && systemctl is-active --quiet ufw; then
    step "Firewall"
    for net in 192.168.0.0/16 10.0.0.0/8 172.16.0.0/12; do
        sudo ufw allow proto udp from "$net" to any port 319,320 comment "AirPlay clock"
        sudo ufw allow proto tcp from "$net" to any port 3689 comment "AirPlay remote"
    done
fi

# The menu bar's HomePod panel. Sound does not need it: it reads and sets
# volume, and shows and controls what a phone or Siri is playing. It has its
# own environment, rebuilt when the system's Python has moved on.
step "HomePod control"
CONTROL="${XDG_DATA_HOME:-$HOME/.local/share}/liquid-glass/homepod"
if ! "$CONTROL/bin/python" -c 'import pyatv' 2>/dev/null; then
    python3 -m venv --clear "$CONTROL"
    # pyatv 0.18.0 does not work with srptools 1.0.
    "$CONTROL/bin/pip" install --quiet --disable-pip-version-check \
        'pyatv==0.18.0' 'srptools<1.0'
fi
echo "Installed in $CONTROL"

RULES="${XDG_CONFIG_HOME:-$HOME/.config}/pipewire/client.conf.d"
mkdir -p "$RULES"
cat >"$RULES/50-airplay-channels.conf" <<'EOF'
# Written by liquid-glass/scripts/setup-airplay.sh.
#
# pw-airplay's speakers announce their channels only once something has
# played. Until then the desktop shell cannot read or set their volume.
stream.rules = [
    {   matches = [ { node.name = "~airplay2_sink.*" } ]
        actions = { update-props = { audio.position = "FL,FR" } }
    }
]
EOF

step "Restarting audio"
systemctl --user restart pipewire pipewire-pulse wireplumber
systemctl --user restart pw-airplay-engine pw-airplay

step "Looking for speakers"
found="$(timeout 8 avahi-browse -tp _airplay._tcp 2>/dev/null | grep '^+' || true)"
if [[ -n "$found" ]]; then
    echo "Found one. Choose it in the menu bar's Sound menu."
else
    cat <<EOF
AirPlay is installed, but no speaker answered on this network.
The speaker and this computer must be on the same network. A second router
between them hides the speaker: put that router in access point mode.
EOF
fi
