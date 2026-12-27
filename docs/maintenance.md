# Updates and recovery

**English** · [Español](mantenimiento.md)

Before updating, open **Ajustes → Copias de seguridad**, create a manual backup and verify its integrity. Backups live in `~/.local/state/aetheris-respaldo/`. You can restore preferences alone or restore the shell with its settings.

Back up your documents and operating system separately. Restoring the desktop leaves installed packages, including the kernel and graphics drivers, at their current versions.

## Arch Linux

1. Open **Ajustes → Actualizaciones → Buscar**. The initial check uses a separate copy of the package databases.
2. Select **Ver paquetes y versiones** to filter updates. **Actualizar el sistema** creates and verifies a desktop backup before proceeding.
3. Authorize Pacman through Polkit. Aetheris never asks for or stores your password. Pacman synchronizes repositories and calculates the full upgrade. Review the final list and prompts. When several providers are available, accept the proposed one or cancel.
4. If you close Settings, return to **Actualizaciones** for logs and prompts. Confirmations expire after 30 minutes. Stay signed in and avoid restarting during installation. If you cancel after synchronization, complete the full Arch upgrade before installing other packages.

## AUR

Choose **Consultar AUR**. With your consent, Aetheris sends the names of installed foreign packages to aur.archlinux.org, excluding Aetheris and Caelestia. The check compares published versions. A new Git revision will only appear if the AUR version changes.

Review one package at a time. Aetheris checks Arch again and asks you to finish official updates first. Read the PKGBUILD and supporting files. If official dependencies are missing, review their installation with Pacman and check again. AUR-only dependencies need separate review.

Downloads and verification run without elevated privileges in a temporary environment with network access. The build runs offline with up to four CPU equivalents, 8 GiB of memory and 90 minutes. Settings checks the package name and version and displays its SHA-256 digest. Pacman receives a sealed copy of up to 1 GiB.

Recipes with subdirectories, links, binaries, over 64 files or more than 128 KiB of text may require manual intervention. The same applies to extra signing keys and downloads at build time.

AUR packages are community contributions. A checksum alone cannot establish trust. Installation scripts can run as administrator. Cancel if you have doubts. Installation always requires confirmation.

## Verification

`./tests/test-actualizaciones` exercises concurrent operations, stale lists, fragmented prompts, isolated builds, package validation, sealing and cancellation in a temporary Pacman root. It uses a systemd user session and fakeroot. `./tests/test-consultas` checks simulated versions and exclusions. `./tests/test-ventanas` checks settings, Hyprland syntax and simulated mouse events.

Further reading includes [Pacman](https://man.archlinux.org/man/pacman.8.en), [Polkit](https://man.archlinux.org/man/pkexec.1.en), the [AUR](https://wiki.archlinux.org/title/Arch_User_Repository) and [Hyprland](https://wiki.hypr.land/configuring/core/binds/devices/mouse/).
