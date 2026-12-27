# Compilar y probar Aetheris

[English](development.md) · **Español**

El camino más corto para conocer el proyecto es compilarlo y abrir las pruebas. No hace falta sustituir la sesión que usas a diario.

## Entorno de referencia

La primera compilación de esta distribución se hizo en Arch Linux x86_64 con Hyprland 0.57.2, Quickshell Git 0.3.2.r11.g9b0f339, Qt 6.12.1 y Python 3.14.10. Son las versiones probadas en un equipo. La compatibilidad con otras combinaciones sigue abierta.

| Parte | Requisitos |
| --- | --- |
| Construcción | Git, Bash, CMake, Ninja, GCC con C++20, pkgconf, gettext, cabeceras de PAM |
| Interfaz | Qt 6 con QML, Quick Controls, ShaderTools y Multimedia, PipeWire, lm_sensors, libqalculate, aubio, libcava |
| CLI | Python 3.13 o posterior con build, hatchling, Pillow y materialyoucolor |
| Sesión y pruebas | Hyprland con Lua, Quickshell (`qs`), Wayland, Lua y el locale `es_ES.UTF-8` |
| Pruebas específicas | FFmpeg para paletas, PyGObject y libnm para Wi-Fi, systemd de usuario, bubblewrap, makepkg y fakeroot para paquetes |

La extensión nativa de minimización se compila con C++23 solo cuando se detectan las cabeceras de Hyprland 0.57.2. También comprueba la revisión del compositor. Si cambia, revisa [la integración](../herramientas/minimizar.cpp) antes de intentar cargarla.

## Construcción local

```bash
git clone https://github.com/ArialSenki/Aetheris.git
cd Aetheris
./compilar
./verificar
./stage/bin/aetheris --help
./tests/ejecutar
```

Usa una copia de Git porque la compilación lee la revisión actual. Ejecuta los comandos con tu cuenta habitual, sin sudo. Ninja trabaja con dos procesos. Los archivos generados van a `build/`, `dist/` y `stage/`. Las plantillas con `@AETHERIS@` adquieren su ruta definitiva al preparar el perfil.

`./verificar` comprueba la CLI, el enlace de los módulos y la traducción en Quickshell. Necesita una conexión Wayland activa. Consulta las [pruebas](../tests/README.es.md) si solo has cambiado un componente.

## Ensayar la migración

El importador espera que ya existan estos archivos de Caelestia en la cuenta local.

- `~/.config/caelestia/` con `shell.json`, `hypr-vars.lua` y `hypr-user.lua`.
- `~/.config/hypr/` con `hyprland.lua` y `hyprland/execs.lua` compatibles con [perfil.py](../perfil.py).
- `~/.config/quickshell/caelestia/assets/pam.d/` con las políticas de autenticación originales.
- Para el ensayo también se copian `monitors/`, el esquema de color y los datos del fondo de Caelestia.

```bash
./ensayo --perfil
./ensayo
```

El primer comando prepara una copia temporal y valida la configuración de Hyprland. El segundo ensaya la instalación, la protección contra sobrescrituras y el retorno a una copia anterior. Un fallo aquí es motivo para revisar las rutas antes de instalar. No borres tus preferencias para saltarte una comprobación.

## Instalación experimental

Solo en una cuenta de prueba compatible, con una sesión alternativa disponible, ejecuta `./preparar` y después `./comprobar`. El instalador rechaza rutas de destino ocupadas, configuraciones de CLI pendientes de revisar y diferencias en los archivos PAM. Mantiene el gestor de inicio de sesión que ya usas.

| Ruta en tu cuenta | Contenido |
| --- | --- |
| `~/.local/opt/aetheris/1.0.0-rc2/` | Ejecutables y bibliotecas de la versión |
| `~/.config/aetheris/` | Preferencias y configuración importada de Hyprland |
| `~/.config/quickshell/aetheris/` | Interfaz que carga Quickshell |
| `~/.local/state/aetheris/` | Estado y paleta |
| `~/.local/state/aetheris-respaldo/` | Copias del escritorio |

Para iniciar la sesión de prueba desde una consola local sin otra sesión gráfica activa, el lanzador es `~/.local/opt/aetheris/1.0.0-rc2/bin/sesion`. Conserva el acceso a tu sesión anterior. Las pruebas automáticas no introducen contraseñas ni certifican que puedas desbloquear una sesión real.
