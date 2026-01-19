#!/usr/bin/env bash
set -euo pipefail

DIR="$HOME/Pictures/screenshot"
mkdir -p "$DIR"
TIMESTAMP=$(date '+%Y-%m-%d_%H-%M-%S')
FILENAME="$DIR/screenshot_${TIMESTAMP}.png"

# tiny helper: prefer zenity, then rofi, then dmenu
choose_program() {
	if command -v zenity >/dev/null 2>&1; then
		echo "zenity"
	elif command -v rofi >/dev/null 2>&1; then
		echo "rofi"
	elif command -v dmenu >/dev/null 2>&1; then
		echo "dmenu"
	else
		echo "none"
	fi
}

UI=$(choose_program)

# First menu: Area or Full Screen
if [ "$UI" = "zenity" ]; then
	# zenity list returns exit code 1 if cancelled
	choice=$(zenity --list --title="Screenshot" --column="" --width=260 --height=120 "Area" "Full Screen" 2>/dev/null) || choice=""
elif [ "$UI" = "rofi" ]; then
	choice=$(printf "Area\nFull Screen" | rofi -dmenu -p "Screenshot:" -i) || choice=""
elif [ "$UI" = "dmenu" ]; then
	choice=$(printf "Area\nFull Screen" | dmenu -i -p "Screenshot:") || choice=""
else
	# no GUI menu installed; fallback to terminal prompt
	echo "Choose screenshot type: 1) Area  2) Full Screen"
	read -r -p "Type [1/2]: " sel
	case "$sel" in
	1) choice="Area" ;;
	2) choice="Full Screen" ;;
	*) choice="" ;;
	esac
fi

# normalize and act
case "${choice,,}" in
area)
	# area selection: if cancelled, maim will return non-zero
	if ! maim -s "$FILENAME"; then
		notify-send " Screenshot canceled"
		exit 0
	fi
	;;
"full screen" | "fullscreen" | "full-screen")
	if ! maim "$FILENAME"; then
		notify-send "❗ Screenshot failed"
		exit 1
	fi
	;;
*)
	# user cancelled or closed menu
	exit 0
	;;
esac

# copy to clipboard (best-effort)
if [ -f "$FILENAME" ]; then
	xclip -selection clipboard -t image/png -i "$FILENAME" 2>/dev/null || true
else
	notify-send "❗ Screenshot file missing"
	exit 1
fi

# small pause so DE/WM regains keyboard focus after mouse selection
sleep 0.25

# Ask if user wants to rename, using best available UI
if [ "$UI" = "zenity" ]; then
	if zenity --question --title="Rename screenshot?" --text="Rename screenshot?" 2>/dev/null; then
		rename_choice="Yes"
	else
		rename_choice="No"
	fi
elif [ "$UI" = "rofi" ]; then
	rename_choice=$(printf "No\nYes" | rofi -dmenu -p "Rename screenshot?" -i) || rename_choice="No"
elif [ "$UI" = "dmenu" ]; then
	rename_choice=$(printf "No\nYes" | dmenu -i -p "Rename screenshot:") || rename_choice="No"
else
	read -r -p "Rename screenshot? [y/N]: " yn
	case "${yn,,}" in
	y | yes) rename_choice="Yes" ;;
	*) rename_choice="No" ;;
	esac
fi

# If user agreed to rename, prompt for the new name using best UI
if [ "${rename_choice:-No}" = "Yes" ]; then
	sleep 0.08 # give a bit more time for focus
	if [ "$UI" = "zenity" ]; then
		new_name=$(zenity --entry --title="Enter filename" --text="Enter new name (without extension):" 2>/dev/null) || new_name=""
	elif [ "$UI" = "rofi" ]; then
		new_name=$(rofi -dmenu -p "Enter new name (without extension):" -i) || new_name=""
	elif [ "$UI" = "dmenu" ]; then
		new_name=$(dmenu -p "Enter new name (without extension):" -i) || new_name=""
	else
		read -r -p "Enter new name (without extension, leave empty to keep current): " new_name
	fi

	# fallback: if nothing typed (possible focus issue), ask in terminal
	if [ -z "${new_name:-}" ]; then
		if [ -t 0 ]; then
			read -r -p "No input detected. Enter new name (leave empty to keep current): " new_name
		fi
	fi

	if [ -n "${new_name:-}" ]; then
		# sanitize simple problematic characters and spaces
		sanitized=$(echo "$new_name" | tr ' /' '__' | tr -s '_')
		new_file="$DIR/${sanitized}.png"
		if [ -e "$new_file" ]; then
			new_file="$DIR/${sanitized}_${TIMESTAMP}.png"
		fi
		mv -- "$FILENAME" "$new_file"
		FILENAME="$new_file"
	fi
fi

notify-send "Screenshot saved to $FILENAME (copied to clipboard)"
echo "Saved: $FILENAME"
