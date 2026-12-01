#!/bin/bash
# Modified version from Tela Theme [https://github.com/vinceliuice/grub2-themes]
# Grub2 Theme

set -euo pipefail

THEME_DIR="/usr/share/grub/themes"
THEME_NAME="Cyberpunk"
GRUB_DEFAULT_FILE="/etc/default/grub"

# Absolute directory of this script, so it works from any working directory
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
trap 'prompt -e "\n [ Error! ] -> Installation failed at line ${LINENO}"' ERR

# Welcome message
prompt -s "\n\t***************************\n\t* ${THEME_NAME} - Grub2 Theme *\n\t***************************"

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

# Make sure the theme files exist before removing any previous installation
if [[ ! -f "${SCRIPT_DIR}/${THEME_NAME}/theme.txt" ]]; then
    prompt -e "\n [ Error! ] -> ${SCRIPT_DIR}/${THEME_NAME}/theme.txt not found"
    exit 1
fi

if [[ ! -f "${GRUB_DEFAULT_FILE}" ]]; then
    prompt -e "\n [ Error! ] -> ${GRUB_DEFAULT_FILE} not found"
    exit 1
fi

# Replace any previous installation of the theme
prompt -i "\nChecking for the existence of themes directory...\n"
rm -rf -- "${THEME_DIR:?}/${THEME_NAME:?}"
mkdir -p -- "${THEME_DIR}/${THEME_NAME}"

# Copy theme
prompt -i "\nInstalling ${THEME_NAME} theme...\n"
cp -a -- "${SCRIPT_DIR}/${THEME_NAME}/." "${THEME_DIR}/${THEME_NAME}/"

# Set theme
prompt -i "\nSetting ${THEME_NAME} as default...\n"

# Backup grub config only once, so the original settings are preserved
if [[ -e "${GRUB_DEFAULT_FILE}.bak" ]]; then
    prompt -i "Keeping existing backup ${GRUB_DEFAULT_FILE}.bak"
else
    cp -a -- "${GRUB_DEFAULT_FILE}" "${GRUB_DEFAULT_FILE}.bak"
fi

# Remove active GRUB_THEME lines only; commented ones are kept
sed -i -E '/^[[:space:]]*(export[[:space:]]+)?GRUB_THEME=/d' "${GRUB_DEFAULT_FILE}"

# Avoid joining the new line to the last one when the file lacks a final newline
if [[ -s "${GRUB_DEFAULT_FILE}" && -n "$(tail -c 1 "${GRUB_DEFAULT_FILE}")" ]]; then
    echo >> "${GRUB_DEFAULT_FILE}"
fi
echo "GRUB_THEME=\"${THEME_DIR}/${THEME_NAME}/theme.txt\"" >> "${GRUB_DEFAULT_FILE}"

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
    prompt -e " The theme was installed, but you must regenerate grub.cfg manually."
    exit 1
fi

# Success message
prompt -s "\n\t          ***************\n\t          *  All done!  *\n\t          ***************\n"
