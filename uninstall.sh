#!/bin/bash
# Uninstaller for the Cyberpunk Grub2 Theme

set -euo pipefail

THEME_DIR="/usr/share/grub/themes"
THEME_NAME="Cyberpunk"
GRUB_DEFAULT_FILE="/etc/default/grub"
GRUB_BACKUP_FILE="${GRUB_DEFAULT_FILE}.bak"        # original settings, saved by install.sh
GRUB_SHA256_FILE="${GRUB_DEFAULT_FILE}.sha256"     # checksum of the file as modified by install.sh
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

# SHA-256 checksum (first field only) of a file
file_sha256 () {
    sha256sum -- "$1" | cut -d' ' -f1
}

# Checksum stored in the checksum file (first field of the first line)
stored_sha256 () {
    awk 'NR == 1 { print $1; exit }' "$1"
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

if ! has_command sha256sum; then
    prompt -e "\n [ Error! ] -> sha256sum not found (it is part of coreutils)"
    exit 1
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

if [[ "${theme_installed}" == false && "${theme_configured}" == false && ! -f "${GRUB_SHA256_FILE}" ]]; then
    prompt -i "\n${THEME_NAME} theme is not installed. Nothing to do.\n"
    exit 0
fi

# Remove theme files
if [[ "${theme_installed}" == true ]]; then
    prompt -i "\nRemoving ${THEME_DIR}/${THEME_NAME}...\n"
    rm -rf -- "${THEME_DIR:?}/${THEME_NAME:?}"
fi

# Restore the original grub config, but only if the current file is exactly the
# one install.sh produced (its checksum matches); otherwise it was edited since
# then and restoring the backup would discard those edits
grub_restored=false
if [[ -f "${GRUB_SHA256_FILE}" ]]; then
    if [[ ! -f "${GRUB_BACKUP_FILE}" ]]; then
        prompt -w "Checksum found but ${GRUB_BACKUP_FILE} is missing; cannot restore the original settings.\n"
    elif [[ ! -f "${GRUB_DEFAULT_FILE}" ]]; then
        prompt -w "${GRUB_DEFAULT_FILE} not found; cannot verify it against the checksum.\n"
    elif [[ "$(stored_sha256 "${GRUB_SHA256_FILE}")" == "$(file_sha256 "${GRUB_DEFAULT_FILE}")" ]]; then
        prompt -i "\n${GRUB_DEFAULT_FILE} is unchanged since install; restoring ${GRUB_BACKUP_FILE}...\n"
        mv -f -- "${GRUB_BACKUP_FILE}" "${GRUB_DEFAULT_FILE}"
        rm -f -- "${GRUB_SHA256_FILE}"
        grub_restored=true
    else
        prompt -w "${GRUB_DEFAULT_FILE} was changed after install (checksum mismatch); not restoring the backup.\n"
    fi
else
    prompt -i "\nNo checksum file (${GRUB_SHA256_FILE}); the original settings cannot be restored automatically.\n"
fi

# Otherwise unset the theme only if this theme is the one configured
if [[ "${grub_restored}" == true ]]; then
    :
elif [[ "${theme_configured}" == true ]]; then
    prompt -i "\nRemoving GRUB_THEME from ${GRUB_DEFAULT_FILE}...\n"
    sed -i -E "\#${THEME_LINE_RE}#d" "${GRUB_DEFAULT_FILE}"
elif [[ -f "${GRUB_DEFAULT_FILE}" ]] && grep -qE '^[[:space:]]*(export[[:space:]]+)?GRUB_THEME=' "${GRUB_DEFAULT_FILE}"; then
    prompt -w "GRUB_THEME points to another theme; leaving it unchanged.\n"
fi

# Without a restore, the backup made by install.sh still holds the original settings
if [[ "${grub_restored}" == false && -e "${GRUB_BACKUP_FILE}" ]]; then
    prompt -i "Your original settings remain in ${GRUB_BACKUP_FILE}\n"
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
