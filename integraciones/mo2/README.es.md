# Controles de Aetheris en MO2 Revamped

[English](README.md) · **Español**

La variante local reserva el extremo derecho de la barra de herramientas de Qt. La campana y el menú conservan sus acciones, sus zonas de clic y sus atajos. Si la barra no cabe con los nombres de las acciones, el selector de instancias muestra solo su icono hasta recuperar espacio. Esta adaptación no modifica las preferencias guardadas.

La integración se activa cuando MO2 se ejecuta en Wine o Proton y recibe la variable de sesión `AETHERIS_SESSION`. La marca `+aetheris` junto a la versión en el título indica a Aetheris que hay sitio para los controles. El actualizador de MO2 sigue usando la versión original. Las compilaciones sin marca conservan la distribución anterior, con los controles a la izquierda de las acciones de MO2.

## Altura de la barra en Linux

Haz clic con el botón derecho en una zona libre de la barra superior y elige **Barra compacta de Aetheris (Linux)**. Viene activada. La barra centra los iconos y las zonas de clic a la altura de los controles de ventana y deja espacio para el contador de notificaciones. Si cambias el tamaño de los iconos en MO2, el modo compacto también lo tiene en cuenta.

Al desactivar la opción vuelven la altura y los tamaños anteriores. La campana y el menú siguen a la izquierda de los controles de ventana. La opción se guarda en el registro de usuario del prefijo de Wine. No se escribe en la configuración del juego ni se muestra en Windows.

## Mover y ajustar la ventana

En los modos Combinado y Windows, arrastra el espacio vacío de la barra superior o utiliza Super y el botón izquierdo. Al estrechar la ventana, las acciones conservan sus iconos y recuperan los nombres al ampliarla. El modo Original mantiene el mosaico de Hyprland.

La ventana principal comunica el ancho de la barra, los dos extremos del espacio libre y la altura mediante un archivo temporal llamado `aetheris-mo2-bar` en la carpeta temporal del prefijo de Proton. El lector comprueba el proceso y las dimensiones antes de aceptar la zona. La integración excluye juegos y diálogos.

## Al cambiar de versión

El parche se ha probado con MO2 Revamped 2.0.0-rc.6. Desde la raíz de una copia de sus fuentes, comprueba el parche antes de aplicarlo y compila el ejecutable con las herramientas del proyecto.

```bash
parche="/ruta/a/Aetheris/integraciones/mo2/mandos.patch"
git apply --check "$parche" && git apply "$parche"
```

Si las fuentes han cambiado y falla la comprobación, conserva la distribución de compatibilidad mientras adaptas el parche. Guarda el ejecutable anterior antes de sustituirlo con MO2 cerrado. Los perfiles y los mods no requieren cambios.

Desde la raíz de Aetheris, `./tests/test-controles` comprueba la posición con y sin marca, los dos estilos de controles y las exclusiones de juegos y diálogos. En MO2, comprueba que tanto la campana como el menú se abren al pulsar sus iconos tras estrechar y ampliar la ventana.
