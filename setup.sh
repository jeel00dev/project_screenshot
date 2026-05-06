#!/usr/bin/env bash
# setup.sh — TUI installer for screenshot.sh (i3wm + any Linux distro)
set -euo pipefail

# ─── Constants ───────────────────────────────────────────────────────────────
SCRIPT_NAME="screenshot.sh"
INSTALL_DIR="$HOME/.local/bin"
I3_CONFIG="$HOME/.config/i3/config"
I3_CONFIG_ALT="$HOME/.i3/config"
REPO_SCRIPT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/$SCRIPT_NAME"

# ─── Colour helpers (used only when whiptail/dialog is absent) ───────────────
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
CYAN='\033[0;36m'; BOLD='\033[1m'; RESET='\033[0m'

# ─── TUI backend detection ────────────────────────────────────────────────────
detect_tui() {
    if command -v whiptail >/dev/null 2>&1; then echo "whiptail"
    elif command -v dialog  >/dev/null 2>&1; then echo "dialog"
    else echo "plain"
    fi
}
TUI=$(detect_tui)

# ─── TUI wrappers ────────────────────────────────────────────────────────────
tui_msgbox() {   # title body
    local title="$1" body="$2"
    case "$TUI" in
        whiptail) whiptail --title "$title" --msgbox "$body" 16 70 ;;
        dialog)   dialog  --title "$title" --msgbox "$body" 16 70 ;;
        *)        echo -e "${BOLD}[$title]${RESET}\n$body"; read -rp "  Press Enter…" ;;
    esac
}

tui_yesno() {   # title body → 0=yes 1=no
    local title="$1" body="$2"
    case "$TUI" in
        whiptail) whiptail --title "$title" --yesno "$body" 12 70 ;;
        dialog)   dialog  --title "$title" --yesno "$body" 12 70 ;;
        *)        echo -e "${BOLD}[$title]${RESET}\n$body"
                  read -rp "  [y/N]: " yn
                  [[ "${yn,,}" =~ ^y(es)?$ ]] ;;
    esac
}

tui_menu() {   # title body tag1 item1 tag2 item2 …  →  prints chosen tag
    local title="$1" body="$2"; shift 2
    local args=(); local n=0
    while [[ $# -gt 0 ]]; do args+=("$1" "$2"); shift 2; (( n++ )); done
    case "$TUI" in
        whiptail) whiptail --title "$title" --menu "$body" 20 70 "$n" "${args[@]}" 3>&1 1>&2 2>&3 ;;
        dialog)   dialog  --title "$title" --menu "$body" 20 70 "$n" "${args[@]}" 3>&1 1>&2 2>&3 ;;
        *)
            echo -e "${BOLD}[$title]${RESET}\n$body"
            local i=1
            local tags=(); local items=()
            for (( j=0; j<${#args[@]}; j+=2 )); do
                echo "  $i) ${args[j+1]}"; tags+=("${args[j]}"); (( i++ ))
            done
            read -rp "  Choice [1-${#tags[@]}]: " sel
            echo "${tags[$(( sel-1 ))]}" ;;
    esac
}

tui_checklist() {  # title body tag1 item1 on/off tag2 item2 on/off … → prints chosen tags
    local title="$1" body="$2"; shift 2
    local args=(); local n=0
    while [[ $# -gt 0 ]]; do args+=("$1" "$2" "$3"); shift 3; (( n++ )); done
    case "$TUI" in
        whiptail) whiptail --title "$title" --checklist "$body" 20 70 "$n" "${args[@]}" 3>&1 1>&2 2>&3 ;;
        dialog)   dialog  --title "$title" --checklist "$body" 20 70 "$n" "${args[@]}" 3>&1 1>&2 2>&3 ;;
        *)
            echo -e "${BOLD}[$title]${RESET}\n$body"
            local i=1
            local tags=()
            for (( j=0; j<${#args[@]}; j+=3 )); do
                local mark=""; [[ "${args[j+2]}" == "on" ]] && mark="*"
                echo "  $i) [${mark}] ${args[j+1]}"; tags+=("${args[j]}"); (( i++ ))
            done
            read -rp "  Toggle items (e.g. 1 3, or Enter=keep defaults): " sel
            local chosen=()
            for (( j=0; j<${#args[@]}; j+=3 )); do
                [[ "${args[j+2]}" == "on" ]] && chosen+=("${args[j]}")
            done
            if [[ -n "$sel" ]]; then
                chosen=()
                for s in $sel; do
                    chosen+=("${tags[$(( s-1 ))]}")
                done
            fi
            echo "${chosen[*]}" ;;
    esac
}

tui_inputbox() {  # title body default → prints value
    local title="$1" body="$2" default="${3:-}"
    case "$TUI" in
        whiptail) whiptail --title "$title" --inputbox "$body" 10 70 "$default" 3>&1 1>&2 2>&3 ;;
        dialog)   dialog  --title "$title" --inputbox "$body" 10 70 "$default" 3>&1 1>&2 2>&3 ;;
        *)        echo -e "${BOLD}[$title]${RESET}\n$body [default: $default]"
                  read -rp "  > " val
                  echo "${val:-$default}" ;;
    esac
}

tui_gauge() {  # title msg pct
    local title="$1" msg="$2" pct="$3"
    case "$TUI" in
        whiptail) echo "$pct" | whiptail --title "$title" --gauge "$msg" 7 70 0 ;;
        dialog)   echo "$pct" | dialog  --title "$title" --gauge "$msg" 7 70 0 ;;
        *)        echo -e "  [${pct}%] $msg" ;;
    esac
}

# ─── Distro / package-manager detection ──────────────────────────────────────
detect_pm() {
    if   command -v pacman >/dev/null 2>&1; then echo "pacman"
    elif command -v apt    >/dev/null 2>&1; then echo "apt"
    elif command -v dnf    >/dev/null 2>&1; then echo "dnf"
    elif command -v zypper >/dev/null 2>&1; then echo "zypper"
    elif command -v xbps-install >/dev/null 2>&1; then echo "xbps"
    else echo "unknown"
    fi
}

install_pkgs() {  # pkg …
    local pm="$1"; shift
    case "$pm" in
        pacman) sudo pacman -S --needed --noconfirm "$@" ;;
        apt)    sudo apt-get install -y "$@" ;;
        dnf)    sudo dnf install -y "$@" ;;
        zypper) sudo zypper install -y "$@" ;;
        xbps)   sudo xbps-install -Sy "$@" ;;
        *)      tui_msgbox "Error" "Unknown package manager. Install manually: $*"; return 1 ;;
    esac
}

# Map pkg names per distro
pkg_name() {  # pm pkg-alias → real pkg name
    local pm="$1" alias="$2"
    case "$pm:$alias" in
        apt:libnotify)   echo "libnotify-bin" ;;
        dnf:libnotify)   echo "libnotify" ;;
        zypper:libnotify)echo "libnotify-tools" ;;
        xbps:libnotify)  echo "libnotify" ;;
        apt:maim)        echo "maim" ;;
        dnf:maim)        echo "maim" ;;
        zypper:maim)     echo "maim" ;;
        xbps:maim)       echo "maim" ;;
        *)               echo "$alias" ;;   # pacman + fallback: same name
    esac
}

# ─── i3 config helpers ───────────────────────────────────────────────────────
find_i3_config() {
    [[ -f "$I3_CONFIG"     ]] && { echo "$I3_CONFIG";     return; }
    [[ -f "$I3_CONFIG_ALT" ]] && { echo "$I3_CONFIG_ALT"; return; }
    echo ""
}

add_i3_keybind() {
    local config="$1" key="$2" script_path="$3"
    local block
    block=$(cat <<EOF

# ── screenshot keybinding (added by setup.sh) ──
bindsym $key exec --no-startup-id $script_path
EOF
)
    if grep -q "screenshot keybinding" "$config" 2>/dev/null; then
        # already present — update the bindsym line
        sed -i "s|bindsym .* exec --no-startup-id .*screenshot.*|bindsym $key exec --no-startup-id $script_path|" "$config"
    else
        echo "$block" >> "$config"
    fi
}

# ─── Main flow ────────────────────────────────────────────────────────────────
main() {
    clear

    # ── Welcome ──────────────────────────────────────────────────────────────
    tui_msgbox "Screenshot Installer" \
"Welcome to the Screenshot Setup Wizard!

This script will:
  • Detect your Linux distribution
  • Install required dependencies
  • Install screenshot.sh to ~/.local/bin/
  • Optionally configure an i3wm keybinding

Press OK to continue."

    # ── Dependency choices ────────────────────────────────────────────────────
    local pm
    pm=$(detect_pm)

    local optional_ui
    optional_ui=$(tui_menu "Optional UI" \
"Choose your preferred menu launcher for the screenshot dialog.
(The script will still fall back gracefully if not found.)" \
        rofi   "rofi   — keyboard-driven launcher" \
        zenity "zenity — GTK dialog" \
        dmenu  "dmenu  — suckless menu" \
        none   "none   — terminal prompts only")

    # ── Confirm install ───────────────────────────────────────────────────────
    local req_pkgs=("$(pkg_name "$pm" maim)" "xclip" "$(pkg_name "$pm" libnotify)")
    [[ "$optional_ui" != "none" ]] && req_pkgs+=("$optional_ui")

    local pkg_list
    pkg_list=$(printf '  • %s\n' "${req_pkgs[@]}")

    if ! tui_yesno "Confirm" \
"The following packages will be installed via $pm:

$pkg_list

Continue?"; then
        tui_msgbox "Cancelled" "Setup cancelled. No changes were made."
        exit 0
    fi

    # ── Install dependencies ──────────────────────────────────────────────────
    tui_gauge "Installing" "Installing dependencies…" 10
    install_pkgs "$pm" "${req_pkgs[@]}"
    tui_gauge "Installing" "Dependencies installed." 40

    # ── Install script ────────────────────────────────────────────────────────
    if [[ ! -f "$REPO_SCRIPT" ]]; then
        tui_msgbox "Error" "Cannot find $SCRIPT_NAME in $(dirname "$REPO_SCRIPT"). Aborting."
        exit 1
    fi

    mkdir -p "$INSTALL_DIR"
    cp "$REPO_SCRIPT" "$INSTALL_DIR/screenshot"
    chmod +x "$INSTALL_DIR/screenshot"
    tui_gauge "Installing" "Script installed to $INSTALL_DIR/screenshot" 60

    # Ensure install dir is on PATH
    if ! echo "$PATH" | grep -q "$INSTALL_DIR"; then
        local shell_rc="$HOME/.bashrc"
        [[ -n "${ZSH_VERSION:-}" || "$SHELL" == */zsh ]] && shell_rc="$HOME/.zshrc"
        if ! grep -q "$INSTALL_DIR" "$shell_rc" 2>/dev/null; then
            echo "export PATH=\"$INSTALL_DIR:\$PATH\"" >> "$shell_rc"
        fi
    fi

    # ── i3 keybinding ─────────────────────────────────────────────────────────
    local i3cfg
    i3cfg=$(find_i3_config)

    if [[ -n "$i3cfg" ]]; then
        if tui_yesno "i3wm Keybinding" \
"i3 config found at:
  $i3cfg

Configure a screenshot keybinding?"; then

            local key
            key=$(tui_menu "Keybinding" "Choose a keybinding for the screenshot script:" \
                "Print"           "Print Screen (recommended)" \
                "\$mod+Print"     "\$mod + Print Screen" \
                "\$mod+shift+s"   "\$mod + Shift + S" \
                "custom"          "Enter custom keybind")

            if [[ "$key" == "custom" ]]; then
                key=$(tui_inputbox "Custom Keybind" \
                    "Enter i3 keybind (e.g. \$mod+ctrl+p):" "\$mod+Print")
            fi

            add_i3_keybind "$i3cfg" "$key" "$INSTALL_DIR/screenshot"
            tui_gauge "Configuring" "i3 keybinding set: $key" 85

            tui_msgbox "Reload i3" \
"Keybinding added to $i3cfg.

Reload i3 now:
  \$mod + Shift + R

Or run:
  i3-msg reload"
        fi
    else
        tui_msgbox "i3 Config Not Found" \
"No i3 config detected at the usual locations:
  ~/.config/i3/config
  ~/.i3/config

You can add this manually later:
  bindsym Print exec --no-startup-id $INSTALL_DIR/screenshot"
    fi

    tui_gauge "Done" "Installation complete!" 100

    # ── Summary ───────────────────────────────────────────────────────────────
    local i3_note="No i3 config found — add keybind manually."
    [[ -n "$i3cfg" ]] && i3_note="Keybinding configured in: $i3cfg"

    tui_msgbox "Setup Complete" \
"Installation finished successfully!

  Script location : $INSTALL_DIR/screenshot
  Save directory  : ~/Pictures/screenshot/
  UI launcher     : ${optional_ui}
  i3 config       : $i3_note

Run the script any time:
  screenshot

Or via your configured keybind in i3wm."
}

main "$@"
