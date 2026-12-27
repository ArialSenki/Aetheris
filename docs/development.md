# Build and test Aetheris

**English** · [Español](desarrollo.md)

Start with a local build and the tests. You can leave your everyday desktop running.

## Reference environment

We built this distribution on Arch Linux x86_64 with Hyprland 0.57.2, Quickshell Git 0.3.2.r11.g9b0f339, Qt 6.12.1 and Python 3.14.10. Other combinations still need testing.

| Area | Requirements |
| --- | --- |
| Build | Git, Bash, CMake, Ninja, GCC with C++20, pkgconf, gettext, PAM headers |
| Shell | Qt 6 with QML, Quick Controls, ShaderTools and Multimedia, PipeWire, lm_sensors, libqalculate, aubio, libcava |
| CLI | Python 3.13 or later with build, hatchling, Pillow and materialyoucolor |
| Session and tests | Hyprland with Lua, Quickshell (`qs`), Wayland, Lua and the `es_ES.UTF-8` locale |
| Additional tests | FFmpeg for palettes, PyGObject and libnm for Wi-Fi, a systemd user session, bubblewrap, makepkg and fakeroot for packages |

The native minimize plugin builds with C++23 when Hyprland 0.57.2 headers are available. It also checks the compositor revision. Review [the integration](../herramientas/minimizar.cpp) before loading it against a different revision.

## Local build

```bash
git clone https://github.com/ArialSenki/Aetheris.git
cd Aetheris
./compilar
./verificar
./stage/bin/aetheris --help
./tests/ejecutar
```

The build reads the current Git revision, so use a checkout. Run these commands without sudo. Ninja uses two workers. Generated files go into `build/`, `dist/` and `stage/`. The installer fills in the final paths in templates containing `@AETHERIS@`.

`./verificar` checks the CLI, library linking and Spanish translations in Quickshell. It requires an active Wayland connection. See the [testing guide](../tests/README.md) to check one component at a time.

## Test the migration

The importer expects these files in your account.

- `~/.config/caelestia/` containing `shell.json`, `hypr-vars.lua` and `hypr-user.lua`.
- `~/.config/hypr/` with `hyprland.lua` and `hyprland/execs.lua` compatible with [perfil.py](../perfil.py).
- `~/.config/quickshell/caelestia/assets/pam.d/` containing the original authentication policies.
- The rehearsal also copies `monitors/`, the Caelestia color scheme and wallpaper data.

```bash
./ensayo --perfil
./ensayo
```

The first command validates a temporary copy of the Hyprland configuration. The second rehearses installation, overwrite protection and recovery. If either fails, check the paths before installing. Keep your preferences intact while investigating.

## Experimental installation

Use a compatible test account with another working session available. Run `./preparar` followed by `./comprobar`. The installer stops if destination paths are occupied, CLI settings need review or PAM files differ. It leaves your login manager in place.

| Path | Contents |
| --- | --- |
| `~/.local/opt/aetheris/1.0.0-rc2/` | Executables and libraries |
| `~/.config/aetheris/` | Preferences and imported Hyprland configuration |
| `~/.config/quickshell/aetheris/` | Shell loaded by Quickshell |
| `~/.local/state/aetheris/` | State and palette |
| `~/.local/state/aetheris-respaldo/` | Desktop backups |

From a local console with no other graphical session running, launch `~/.local/opt/aetheris/1.0.0-rc2/bin/sesion`. Keep access to your previous session. Automated tests never enter passwords and cannot confirm that you can unlock a real session.
