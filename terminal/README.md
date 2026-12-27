# Aetheris terminal

**English** · [Español](README.es.md)

The optional Fish profile adds a short greeting, the current folder in the title, shortcut help and session colors. It keeps Starship, your aliases and your original Foot settings. The Foot profile keeps your font, reserves 36 pixels at the top for dragging and window controls, sets opacity to 93% and retains 20,000 lines of scrollback.

Super + T launches `~/.local/bin/aetheris-terminal`. Apps launched from Aetheris menus use the same command when they request a terminal. Calling `foot` directly uses your regular window configuration. The Fish greeting appears in interactive local Aetheris terminals. Existing terminals and Caelestia sessions keep their settings.

Type `aetheris-ayuda` for shortcuts. Ctrl + Shift + Home or End jumps through scrollback. Ctrl + Shift + Y lets you copy a URL.

## Install and check

From this directory, run `./instalar` once inside Aetheris. It checks your files, backs up terminal preferences to `~/.local/state/aetheris-terminal/<date>/` and refuses to overwrite an existing profile. Hyprland picks up the shortcut when it next reads its configuration. The installer leaves the current desktop running.

`./comprobar` checks the Lua and JSON settings and both Foot profiles without opening windows. It tests Fish in a temporary directory with and without Aetheris, including narrow windows, color, SSH and noninteractive sessions.

## Restore your previous configuration

Remove only the added `terminal` field from `~/.config/aetheris/hypr-vars.lua`. Set `general.apps.terminal` back to `["foot"]` in `~/.config/aetheris/shell.json`. Move `~/.config/fish/conf.d/aetheris.fish` outside `conf.d`. Compare with your backup to preserve later changes. Keep the launcher installed until Hyprland and Aetheris have reloaded their settings.
