# Where Aetheris comes from

**English** · [Español](origen.md)

[Caelestia](https://github.com/caelestia-dots/caelestia) maintains its desktop configuration, shell and command-line tools in separate projects. Aetheris brings two of them together. The Hyprland profile still comes from the local user account.

| Component | Upstream history and license | Local source |
| --- | --- | --- |
| [Shell 2.6.0](https://github.com/caelestia-dots/shell/tree/e357dfb27efd6fdc1313cf6f39e6003df4429a3b) | [History](https://github.com/caelestia-dots/shell/commits/e357dfb27efd6fdc1313cf6f39e6003df4429a3b/) · [License](../shell/LICENSE) | [shell](../shell/) |
| [CLI 1.1.4](https://github.com/caelestia-dots/cli/tree/0a835419036758daa3600c50a52f38f2a4136e80) | [History](https://github.com/caelestia-dots/cli/commits/0a835419036758daa3600c50a52f38f2a4136e80/) · [License](../cli/LICENSE) | [cli](../cli/) |

[BASE](../BASE) records those commits in order. Both `README.upstream.md` files preserve the original guides. Their installation instructions apply to Caelestia.

The December 2026 edition of Aetheris changes the interface, launcher, session profile, window integration and maintenance tools. This repository’s history begins with the combined sources. Upstream changes are reviewed individually before adoption.

The `Caelestia` QML imports and `caelestia:` shortcut identifiers keep existing Hyprland bindings working. Quickshell identifies this session as `aetheris`.

## Bundled components

- [Google Sans Flex license](../shell/assets/google-sans-flex/LICENSE)
- [rgbcx license](../shell/plugin/3rdparty/rgbcx/LICENSE)

The build copies these licenses alongside the shell and CLI licenses in `stage/share/licenses/`.
