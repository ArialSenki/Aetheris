# Terminal de Aetheris

[English](README.md) · **Español**

Este perfil local añade un saludo breve, un título con la carpeta de trabajo, una ayuda de teclado y los colores de la sesión a Fish. Conserva Starship, los alias y la configuración original de Foot. El perfil de Foot usa la fuente existente, reserva un margen superior de 36 píxeles para arrastrar la ventana y usar sus controles, aumenta la opacidad al 93 % y conserva 20 000 líneas de historial.

Al abrir una terminal con Super + T, Hyprland ejecuta `~/.local/bin/aetheris-terminal`. Las aplicaciones iniciadas desde los menús de Aetheris usan el mismo programa cuando solicitan una terminal. Los programas que invoquen directamente `foot` conservan su configuración normal de ventana. El saludo de Fish se carga en terminales locales interactivas dentro de Aetheris. Las sesiones de Caelestia mantienen su perfil. Las terminales que ya estén abiertas conservan sus ajustes.

Escribe `aetheris-ayuda` para consultar los atajos. Con el perfil de Foot de Aetheris, Ctrl + Mayús + Inicio y Fin permiten moverse por todo el historial y Ctrl + Mayús + Y permite copiar una URL.

## Instalación y comprobación

`./instalar` está pensado para la primera instalación en una sesión de Aetheris. Comprueba los archivos, respalda los selectores de terminal en `~/.local/state/aetheris-terminal/<fecha>/` y evita sobrescribir un perfil existente. No recarga el escritorio. Hyprland aplica el nuevo acceso al volver a leer su configuración.

`./comprobar` verifica los selectores de Lua y JSON, comprueba los dos perfiles de Foot sin abrir ventanas y prueba Fish en un directorio temporal con y sin Aetheris, en modo estrecho, con color, con SSH y sin interacción.

## Volver a la configuración anterior

En `~/.config/aetheris/hypr-vars.lua` quita solo el campo `terminal` añadido. En `~/.config/aetheris/shell.json` devuelve `general.apps.terminal` a `["foot"]`. Mueve `~/.config/fish/conf.d/aetheris.fish` fuera de `conf.d`. Consulta el respaldo para conservar cualquier cambio posterior en otros ajustes. Mantén el ejecutable instalado hasta que Hyprland y Aetheris hayan vuelto a leer las preferencias.
