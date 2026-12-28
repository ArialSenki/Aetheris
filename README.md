<p align="center">
  <img src="docs/aetheris.gif" width="172" alt="A star, two orbits and a constellation">
</p>

<h1 align="center">Aetheris</h1>
<p align="center">A desktop for Arch Linux, built with Hyprland and Quickshell.</p>
<p align="center"><a href="README.md">English</a> · <a href="README.es.md">Español</a></p>

> [!IMPORTANT]
> **1.0.0-rc2 · Source preview**
> I recommend reviewing the code or trying it in a disposable account. You'll need an existing Caelestia profile with a Lua-based Hyprland configuration. The desktop is in Spanish. Migration, backups and recovery still have known issues, so keep your everyday profile separate. [Roadmap](docs/status.md)

Aetheris started with two screens. I wanted a game running full screen on one and a browser and a conversation side by side on the other. When I switched back, I wanted to find every window exactly where I’d left it.

That’s how **Hybrid mode** came about. Open two apps and they share the screen. Drag the divider to give one more room. Pull a window free when you need to move it across the desktop. If you prefer to keep everything tiled or floating, you can do that too.

Aetheris brings the [Caelestia](https://github.com/caelestia-dots/caelestia) shell and CLI together in one repository, with its own profile and release schedule. This independent fork was modified by ArialSenki on December 27, 2026 and is distributed under the [GNU GPL v3](LICENSE). Please report issues with this version here.

## A quick tour

- **Start menu**. Choose what appears when you press Super. Keep just the app launcher if you like.
- **Displays**. Arrange monitors on a map, choose the primary display and try a different refresh rate. If the screen goes blank, let the countdown expire to restore the previous mode.
- **Panels**. Hide the bar on your gaming monitor and keep it within reach on your laptop.
- **Windows**. Drag to an edge, pick a layout and fill the remaining spaces with other apps. [Gestures and shortcuts](docs/windows.md).
- **Maintenance**. Review Arch and AUR updates before confirming, and back up your preferences. [Updates and recovery](docs/maintenance.md).

## Try it locally

You can build the shell while your current desktop is running. Installing a profile requires a compatible Caelestia setup with a Lua-based Hyprland configuration. On a fresh Arch installation, read the [requirements and limitations](docs/development.md) first.

Clone the repository with Git. The automatic source archives on GitHub lack the Git metadata the build needs. From the root of your checkout, run these commands as a regular user in a Wayland session.

```bash
./compilar
./verificar
./tests/ejecutar
```

The build lands in `stage/`. To try the migration in a temporary directory, follow the [development guide](docs/development.md#test-the-migration).

## Find your way around

| To change… | Start here |
| --- | --- |
| A menu, the bar or an animation | [QML shell and Qt plugins](shell/) |
| A command or a color palette | [Python CLI](cli/) |
| Window behavior or display management | [System integration](mantenimiento/) |
| A translation | [Spanish catalog](idioma/es_ES.po) |
| The Foot profile or MO2 controls | [Terminal](terminal/) · [MO2 Revamped](integraciones/mo2/) |
| A test | [Testing guide](tests/README.md) |

## Credits

Thanks to the Caelestia team and contributors whose work made Aetheris possible. See [Origins and licenses](docs/origins.md) for the exact revisions, upstream histories and bundled components. If you’d like to help, read [Contributing](CONTRIBUTING.md).
