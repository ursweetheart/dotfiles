#!/bin/sh
# Bluetooth menu (rofi + bluetoothctl). Opened by clicking Bluetooth on the bar.
# `bluetooth-menu.sh status` prints the bar label instead.

notify() { notify-send -a "Bluetooth" "$1" "$2" 2>/dev/null; }
# timeout: bluetoothctl waits forever if the bluetooth service is down
bt() { timeout 5 bluetoothctl "$@"; }
powered() { bt show | grep -q "Powered: yes"; }

if [ "$1" = status ]; then
    if ! powered; then
        echo "%{F#586E75}󰂲 BT%{F-}"
        exit 0
    fi
    # "name 88%", without the % for devices that don't report a battery
    names=$(bt devices Connected | while read -r _ mac name; do
        level=$(bt info "$mac" | sed -n 's/.*Battery Percentage:.*(\([0-9]*\)).*/\1/p')
        echo "$name${level:+ $level%}"
    done | paste -sd, -)
    if [ -n "$names" ]; then echo "󰂱 $names"; else echo "󰂯"; fi
    exit 0
fi

if ! powered; then
    choice=$(printf '󰂯  Turn Bluetooth on\n' | rofi -dmenu -i -p "Bluetooth")
    [ -z "$choice" ] && exit 0
    if bt power on >/dev/null; then
        notify "Bluetooth turned on" "Click Bluetooth on the bar again to pick a device."
    else
        notify "Couldn't turn Bluetooth on" "It may be blocked, check: rfkill list"
    fi
    exit 0
fi

# Paired devices as "connected<TAB>MAC<TAB>name"
connected=$(bt devices Connected)
list=$(bt devices Paired | while read -r _ mac name; do
    c=""
    printf '%s\n' "$connected" | grep -q "$mac" && c="*"
    printf '%s\t%s\t%s\n' "$c" "$mac" "$name"
done)

menu=$(printf '%s\n' "$list" | awk -F'\t' 'NF {
    if ($1 == "*") print "󰂱  " $3 "  (connected)"; else print "󰂯  " $3
}')

header="󰍉  Scan for new devices
󰂲  Turn Bluetooth off"
items=$header
[ -n "$menu" ] && items="$header
$menu"

choice=$(printf '%s\n' "$items" | rofi -dmenu -i -p "Bluetooth" -format i)
[ -z "$choice" ] && exit 0

headers=$(printf '%s\n' "$header" | wc -l)
if [ "$choice" -lt "$headers" ]; then
    case "$(printf '%s\n' "$header" | sed -n "$((choice + 1))p")" in
        *off*) bt power off >/dev/null && notify "Bluetooth turned off" ;;
        *Scan*)
            notify "Bluetooth" "Scanning for 10 seconds... put your device in pairing mode."
            # keep scanning while the menu is open so found devices stay cached
            bluetoothctl --timeout 120 scan on >/dev/null 2>&1 &
            scan_pid=$!
            sleep 10
            # new devices only, skip ones with no name (shown as their address)
            paired_macs=$(printf '%s\n' "$list" | cut -f2)
            found=$(bt devices | while read -r _ mac name; do
                printf '%s\n' "$paired_macs" | grep -q "$mac" && continue
                [ "$name" = "$(printf '%s' "$mac" | tr ':' '-')" ] && continue
                printf '%s\t%s\n' "$mac" "$name"
            done)
            if [ -z "$found" ]; then
                kill "$scan_pid" 2>/dev/null
                notify "No new devices found" "Is the device in pairing mode?"
                exit 0
            fi
            pick=$(printf '%s\n' "$found" | cut -f2 | rofi -dmenu -i -p "Pair with" -format i)
            kill "$scan_pid" 2>/dev/null
            [ -z "$pick" ] && exit 0
            mac=$(printf '%s\n' "$found" | sed -n "$((pick + 1))p" | cut -f1)
            name=$(printf '%s\n' "$found" | sed -n "$((pick + 1))p" | cut -f2)
            notify "Pairing..." "$name"
            # shortcut: no PIN/passkey prompt, so only "just works" devices (headphones, mice, speakers) pair; use bluetoothctl for keyboards/phones
            if out=$(timeout 30 bluetoothctl pair "$mac" 2>&1) && bt trust "$mac" >/dev/null \
                && out=$(bt connect "$mac" 2>&1); then
                notify "Connected" "$name"
            else
                notify "Couldn't pair with $name" "$(printf '%s' "$out" | tail -n 2)"
            fi
            ;;
    esac
    exit 0
fi

row=$(printf '%s\n' "$list" | sed -n "$((choice - headers + 1))p")
mac=$(printf '%s' "$row" | cut -f2)
name=$(printf '%s' "$row" | cut -f3)
[ -z "$mac" ] && exit 0

if [ "$(printf '%s' "$row" | cut -f1)" = "*" ]; then
    bt disconnect "$mac" >/dev/null && notify "Disconnected" "$name"
elif out=$(bt connect "$mac" 2>&1); then
    notify "Connected" "$name"
else
    notify "Couldn't connect to $name" "$(printf '%s' "$out" | tail -n 2)"
fi
