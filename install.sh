#!/bin/bash
# Modified version from Tela Theme [https://github.com/vinceliuice/grub2-themes]
# Grub2 Theme

set -euo pipefail

THEME_DIR="/usr/share/grub/themes"
THEME_NAME="Cyberpunk"
GRUB_DEFAULT_FILE="/etc/default/grub"
GRUB_BACKUP_FILE="${GRUB_DEFAULT_FILE}.bak"        # original settings, saved before the first change
GRUB_SHA256_FILE="${GRUB_DEFAULT_FILE}.sha256"     # checksum of the file as modified by this installer

# Graphics settings: without them GRUB may pick a low resolution on its own,
# which makes the theme look zoomed in and cuts the footer text
GRUB_GFXMODE_VALUE="1920x1080,auto"
GRUB_GFXPAYLOAD_VALUE="keep"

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

# SHA-256 checksum (first field only) of a file
file_sha256 () {
    sha256sum -- "$1" | cut -d' ' -f1
}

# Checksum stored in the checksum file (first field of the first line)
stored_sha256 () {
    awk 'NR == 1 { print $1; exit }' "$1"
}

# Make sure the GRUB defaults file ends with a newline, so appended lines do
# not get joined to the last one
ensure_final_newline () {
    if [[ -s "${GRUB_DEFAULT_FILE}" && -n "$(tail -c 1 "${GRUB_DEFAULT_FILE}")" ]]; then
        echo >> "${GRUB_DEFAULT_FILE}"
    fi
}

# Set a GRUB option in the defaults file: set_grub_option NAME VALUE [ANCHOR]
#   1. An active (uncommented) line already exists: keep the user's value.
#   2. Only a commented line exists: add the active line right below it, in the
#      same section, and keep the comment untouched.
#   3. Neither exists: add the line below the ANCHOR option (active or
#      commented) when given, or at the end of the file.
set_grub_option () {
    local name="$1" value="$2" anchor="${3:-}"
    local line="${name}=${value}" current n

    current="$(grep -E "^[[:space:]]*(export[[:space:]]+)?${name}=" "${GRUB_DEFAULT_FILE}" | tail -n 1 || true)"
    if [[ -n "${current}" ]]; then
        prompt -i "Keeping existing setting: ${current}"
        return 0
    fi

    n="$(grep -nE "^[[:space:]]*#[[:space:]]*${name}=" "${GRUB_DEFAULT_FILE}" | tail -n 1 | cut -d: -f1 || true)"
    if [[ -z "${n}" && -n "${anchor}" ]]; then
        n="$(grep -nE "^[[:space:]]*#?[[:space:]]*(export[[:space:]]+)?${anchor}=" "${GRUB_DEFAULT_FILE}" | tail -n 1 | cut -d: -f1 || true)"
    fi

    if [[ -n "${n}" ]]; then
        sed -i "${n}a ${line}" "${GRUB_DEFAULT_FILE}"
    else
        ensure_final_newline
        echo "${line}" >> "${GRUB_DEFAULT_FILE}"
    fi
    prompt -i "Added ${line}"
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

# The checksum is what lets the uninstaller know the file was not edited since
if ! has_command sha256sum; then
    prompt -e "\n [ Error! ] -> sha256sum not found (it is part of coreutils)"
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

# Back up the original grub config. An existing backup is never overwritten, so
# reinstalling cannot replace the original settings with a modified file.
if [[ -e "${GRUB_BACKUP_FILE}" ]]; then
    if [[ -f "${GRUB_SHA256_FILE}" && "$(stored_sha256 "${GRUB_SHA256_FILE}")" == "$(file_sha256 "${GRUB_DEFAULT_FILE}")" ]]; then
        prompt -i "${GRUB_DEFAULT_FILE} was modified by a previous install; keeping backup ${GRUB_BACKUP_FILE}"
    else
        prompt -i "Keeping existing backup ${GRUB_BACKUP_FILE}"
    fi
else
    cp -a -- "${GRUB_DEFAULT_FILE}" "${GRUB_BACKUP_FILE}"
    prompt -i "Original settings saved to ${GRUB_BACKUP_FILE}"
fi

# Remove active GRUB_THEME lines only; commented ones are kept
sed -i -E '/^[[:space:]]*(export[[:space:]]+)?GRUB_THEME=/d' "${GRUB_DEFAULT_FILE}"

# Graphics resolution and payload (existing settings are respected)
prompt -i "\nChecking graphics settings...\n"
set_grub_option "GRUB_GFXMODE" "${GRUB_GFXMODE_VALUE}"
set_grub_option "GRUB_GFXPAYLOAD_LINUX" "${GRUB_GFXPAYLOAD_VALUE}" "GRUB_GFXMODE"

ensure_final_newline
echo "GRUB_THEME=\"${THEME_DIR}/${THEME_NAME}/theme.txt\"" >> "${GRUB_DEFAULT_FILE}"

# Record the checksum of the modified file; the uninstaller restores the backup
# only if the file still matches it
sha256sum -- "${GRUB_DEFAULT_FILE}" > "${GRUB_SHA256_FILE}"
chmod 644 -- "${GRUB_SHA256_FILE}"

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
