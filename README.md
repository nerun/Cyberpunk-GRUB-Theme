# Cyberpunk Theme for GRUB Bootloader

A GRUB Bootloader Theme Inspired by Cyberpunk 2077 Video Game.

Compatible with GRUB 2.14.

![Preview](assets/screenshot.png)

## Install

Download, extract, enter the extract folder:

```shell
$ wget https://github.com/nerun/Cyberpunk-GRUB-Theme/archive/refs/heads/main.zip
$ unzip main.zip
$ cd Cyberpunk-GRUB-Theme-main
```

Install:

```shell
$ sudo ./install.sh
```

Uninstall:

```shell
$ sudo ./uninstall.sh
```

> [!NOTE]
> The installer saves your original `/etc/default/grub` as `/etc/default/grub.bak` (never overwriting an existing backup) and records the SHA-256 of the modified file in `/etc/default/grub.sha256`. The uninstaller restores the backup only if `/etc/default/grub` still matches that checksum; if you edited it after installing, it just removes the `GRUB_THEME` line and keeps your changes.

> [!NOTE]
> Tested and best viewed on the resoultion 1920x1080.
