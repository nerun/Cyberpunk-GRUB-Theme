#!/bin/bash
# Uninstaller for the Cyberpunk Grub2 Theme

set -euo pipefail

THEME_DIR="/usr/share/grub/themes"
THEME_NAME="Cyberpunk"
GRUB_DEFAULT_FILE="/etc/default/grub"
THEME_FILE="${THEME_DIR}/${THEME_NAME}/theme.txt"

# Absolute directory of this script, used to re-run it through sudo
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

#COLORS
CDEF="\033[0m"                                      # default color
b_CGSC="\033[1;32m"                                 # bold success color
b_CRER="\033[1;31m"                                 # bold error color
b_CWAR="\033[1;33m"                                 # bold warning color
b_CCIN="\033[1;36m"                                 # bold info color

# Print a message; the optional first argument selects its color
prompt () {
    case "${1:-}" in
        "-s"|"--success")
            shift; echo -e "${b_CGSC}$*${CDEF}";;       # print success message
        "-e"|"--error")
            shift; echo -e "${b_CRER}$*${CDEF}" >&2;;   # print error message
        "-w"|"--warning")
            shift; echo -e "${b_CWAR}$*${CDEF}";;       # print warning message
        "-i"|"--info")
            shift; echo -e "${b_CCIN}$*${CDEF}";;       # print info message
        *)
            echo -e "$*";;
    esac
}

# Check command availability
has_command () {
    command -v "$1" > /dev/null 2>&1
}

# Report any command that fails unexpectedly (set -e stops the script)
trap 'prompt -e "\n [ Error! ] -> Uninstallation failed at line ${LINENO}"' ERR

# Welcome message
prompt -s "\n\t***************************************\n\t* ${THEME_NAME} - Grub2 Theme Uninstaller *\n\t***************************************"

prompt -w "\nChecking for root access...\n"

# Re-run the script through sudo when not running as root
if [[ "${EUID}" -ne 0 ]]; then
    if ! has_command sudo; then
        prompt -e "\n [ Error! ] -> Run me as root"
        exit 1
    fi
    prompt -w "Root access is required, re-running with sudo...\n"
    exec sudo -- bash "${SCRIPT_DIR}/$(basename -- "${BASH_SOURCE[0]}")" "$@"
fi

# Escape the theme path so it can be used literally in a sed regular expression
THEME_FILE_RE="$(printf '%s' "${THEME_FILE}" | sed 's/[][\.*^$/+?(){}|]/\\&/g')"

# Matches only active GRUB_THEME lines that point to this theme
THEME_LINE_RE="^[[:space:]]*(export[[:space:]]+)?GRUB_THEME=[\"']?${THEME_FILE_RE}[\"']?[[:space:]]*$"

theme_installed=false
theme_configured=false
[[ -e "${THEME_DIR}/${THEME_NAME}" ]] && theme_installed=true
if [[ -f "${GRUB_DEFAULT_FILE}" ]] && grep -qE "${THEME_LINE_RE}" "${GRUB_DEFAULT_FILE}"; then
    theme_configured=true
fi

if [[ "${theme_installed}" == false && "${theme_configured}" == false ]]; then
    prompt -i "\n${THEME_NAME} theme is not installed. Nothing to do.\n"
    exit 0
fi

# Remove theme files
if [[ "${theme_installed}" == true ]]; then
    prompt -i "\nRemoving ${THEME_DIR}/${THEME_NAME}...\n"
    rm -rf -- "${THEME_DIR:?}/${THEME_NAME:?}"
fi

# Unset the theme only if this theme is the one configured
if [[ "${theme_configured}" == true ]]; then
    prompt -i "\nRemoving GRUB_THEME from ${GRUB_DEFAULT_FILE}...\n"
    sed -i -E "\#${THEME_LINE_RE}#d" "${GRUB_DEFAULT_FILE}"
elif [[ -f "${GRUB_DEFAULT_FILE}" ]] && grep -qE '^[[:space:]]*(export[[:space:]]+)?GRUB_THEME=' "${GRUB_DEFAULT_FILE}"; then
    prompt -w "GRUB_THEME points to another theme; leaving it unchanged.\n"
fi

# The backup made by install.sh is kept, since it holds the original settings
if [[ -e "${GRUB_DEFAULT_FILE}.bak" ]]; then
    prompt -i "Your original settings remain in ${GRUB_DEFAULT_FILE}.bak\n"
fi

# Update grub config
prompt -i "\nUpdating grub config...\n"
if has_command update-grub; then
    update-grub
elif has_command grub-mkconfig; then
    grub-mkconfig -o /boot/grub/grub.cfg
elif has_command grub2-mkconfig; then
    # Fedora 34+ and openSUSE keep the real config here, also on EFI systems
    grub2-mkconfig -o /boot/grub2/grub.cfg
else
    prompt -e "\n [ Error! ] -> No update-grub, grub-mkconfig or grub2-mkconfig found."
    prompt -e " The theme was removed, but you must regenerate grub.cfg manually."
    exit 1
fi

# Success message
prompt -s "\n\t          ***************\n\t          *  All done!  *\n\t          ***************\n"
