# De dónde viene Aetheris

[English](origins.md) · **Español**

[Caelestia](https://github.com/caelestia-dots/caelestia) distribuye la configuración del escritorio, la interfaz y las herramientas de terminal en proyectos separados. Aetheris incorpora dos de ellos. El perfil de Hyprland se importa desde la cuenta que lo va a usar.

| Componente | Base y autores | Versión local |
| --- | --- | --- |
| [Shell 2.6.0](https://github.com/caelestia-dots/shell/tree/e357dfb27efd6fdc1313cf6f39e6003df4429a3b) | [Historial](https://github.com/caelestia-dots/shell/commits/e357dfb27efd6fdc1313cf6f39e6003df4429a3b/) · [Licencia](../shell/LICENSE) | [shell](../shell/README.es.md) |
| [CLI 1.1.4](https://github.com/caelestia-dots/cli/tree/0a835419036758daa3600c50a52f38f2a4136e80) | [Historial](https://github.com/caelestia-dots/cli/commits/0a835419036758daa3600c50a52f38f2a4136e80/) · [Licencia](../cli/LICENSE) | [cli](../cli/README.es.md) |

[BASE](../BASE) guarda ambos identificadores de Git en ese orden. Las guías `README.upstream.md` se conservan tal como se publicaron. Sus instrucciones de instalación corresponden a Caelestia.

La edición de Aetheris de diciembre de 2026 modifica la interfaz, el lanzador, el perfil de sesión, la integración de ventanas y las herramientas de mantenimiento. El historial de esta distribución empieza con el código reunido. Los cambios de Caelestia se revisan por separado antes de incorporarlos.

Los nombres de importación QML `Caelestia` y los atajos `caelestia:` permiten utilizar los enlaces ya definidos en Hyprland. Quickshell identifica la sesión como `aetheris`.

## Componentes con licencia propia

- [Google Sans Flex](../shell/assets/google-sans-flex/LICENSE)
- [rgbcx](../shell/plugin/3rdparty/rgbcx/LICENSE)

La compilación copia sus licencias junto con las de la interfaz y la CLI a `stage/share/licenses/`.
