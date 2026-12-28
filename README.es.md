<p align="center">
  <img src="docs/aetheris.gif" width="172" alt="Una estrella entre dos órbitas y una constelación">
</p>

<h1 align="center">Aetheris</h1>
<p align="center">Un escritorio en español para Arch Linux, Hyprland y Quickshell.</p>
<p align="center"><a href="README.md">English</a> · <a href="README.es.md">Español</a></p>

> [!IMPORTANT]
> **1.0.0-rc2 · Vista previa del código fuente**
> Te recomiendo revisar el código o probarlo en una cuenta desechable. Necesitas un perfil previo de Caelestia con Hyprland configurado en Lua. El escritorio está en español. La migración, las copias de seguridad y la restauración aún tienen fallos, así que mantén tu perfil habitual aparte. [Qué funciona y qué falta](docs/estado.md)

Aetheris empezó con dos pantallas. En una quería tener el juego a pantalla completa. En la otra, un navegador y una conversación. Al cambiar de ventana esperaba encontrar cada cosa donde la había dejado, hasta el último píxel.

De ahí salió el modo **Combinado**. Abres dos aplicaciones y se reparten la pantalla. Arrastras el separador para darle más sitio a una. Cuando necesitas ver el fondo, sueltas la ventana y la mueves libremente. Si prefieres trabajar siempre en mosaico o con ventanas flotantes, también puedes hacerlo.

La base es [Caelestia](https://github.com/caelestia-dots/caelestia). Aetheris reúne la interfaz y la línea de comandos en un solo repositorio, con su propio perfil y su propio ritmo de cambios.

Esta es una **versión independiente modificada por ArialSenki el 27 de diciembre de 2026**, distribuida bajo la [GNU GPL v3](LICENSE). Las incidencias de esta versión se atienden en Aetheris.

## Un paseo por el escritorio

- **Inicio**. Elige qué secciones aparecen al pulsar Super. Puedes quedarte solo con las aplicaciones.
- **Pantalla**. Mueve los monitores en el mapa, elige el principal y prueba otra frecuencia. Si la imagen desaparece, deja pasar la cuenta atrás para recuperar el modo anterior.
- **Paneles**. Decide dónde quieres ver la barra. Puedes ocultarla en el monitor de juego y tenerla a mano en el portátil.
- **Ventanas**. Acerca una ventana a un borde, elige la distribución y completa los huecos con las demás aplicaciones. [Gestos y atajos](docs/ventanas.md).
- **Mantenimiento**. Revisa los paquetes de Arch y AUR antes de confirmar y guarda una copia de tus ajustes. [Actualizaciones y recuperación](docs/mantenimiento.md).

## Probar el proyecto

Puedes compilar la interfaz sin cambiar de sesión. Para instalar el perfil todavía necesitas una configuración compatible de Caelestia con Hyprland en Lua. Si partes de una instalación limpia de Arch, empieza por los [requisitos y límites](docs/desarrollo.md).

Clona el repositorio con Git. Los archivos que genera GitHub automáticamente carecen de los metadatos de Git necesarios para compilar. Desde la raíz de tu copia, como usuario normal y en una sesión Wayland, ejecuta

```bash
./compilar
./verificar
./tests/ejecutar
```

El resultado queda en `stage/`. Estos pasos mantienen tu escritorio en marcha. Para probar la migración en un directorio temporal, sigue la [guía de desarrollo](docs/desarrollo.md#ensayar-la-migración).

## Por dentro

| Si quieres cambiar… | Empieza aquí |
| --- | --- |
| Un menú, la barra o una animación | [Interfaz QML y complementos Qt](shell/README.es.md) |
| Un comando o una paleta | [CLI en Python](cli/README.es.md) |
| El movimiento de las ventanas o la gestión de pantallas | [Integración con el sistema](mantenimiento/) |
| Una traducción | [Catálogo en español](idioma/es_ES.po) |
| El perfil de Foot o los controles de MO2 | [Terminal](terminal/README.es.md) · [MO2 Revamped](integraciones/mo2/README.es.md) |
| Una prueba | [Guía de pruebas](tests/README.es.md) |

## Créditos

Gracias al equipo y a quienes contribuyen a Caelestia por el escritorio del que nace Aetheris. El proyecto conserva la [licencia GPL-3.0](LICENSE). En [Origen y licencias](docs/origen.md) están las versiones exactas, los historiales originales y las licencias de los componentes incluidos.

Si quieres participar, consulta la [guía de colaboración](CONTRIBUTING.es.md).
