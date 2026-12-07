#!/bin/sh
# Start, stop or copy the password of the NetworkManager hotspot profile.
set -eu
device=$1
profile='Rice Hotspot'

profile_exists() {
    nmcli -t -f NAME connection show | grep -Fxq "$profile"
}

case "$2" in
    on)
        if profile_exists; then
            nmcli -w 20 connection up id "$profile" ifname "$device"
        else
            nmcli -w 20 device wifi hotspot ifname "$device" con-name "$profile" ssid "$(uname -n) Hotspot"
        fi
        ;;
    off)
        nmcli -w 10 connection down id "$profile"
        ;;
    copy)
        psk=$(nmcli --show-secrets -g 802-11-wireless-security.psk connection show id "$profile")
        [ -n "$psk" ]
        printf '%s' "$psk" | wl-copy --trim-newline >/dev/null 2>&1
        ;;
esac
