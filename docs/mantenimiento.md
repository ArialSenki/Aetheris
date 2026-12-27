# Actualizar y volver atrás

[English](maintenance.md) · **Español**

Antes de actualizar, abre **Ajustes → Copias de seguridad**, crea una copia manual y comprueba su integridad. Las copias del perfil se guardan en `~/.local/state/aetheris-respaldo/`. Puedes recuperar las preferencias o la interfaz junto con sus ajustes.

Una copia de Aetheris cubre el escritorio. Conserva aparte tus documentos y el respaldo del sistema. Si el problema viene de un controlador o del kernel, restaurar la interfaz dejará instalada la misma versión del paquete.

## Arch

1. Abre Ajustes → Actualizaciones → Buscar. La consulta de los repositorios utiliza una copia separada de las bases de datos.
2. Pulsa Ver paquetes y versiones para filtrar los candidatos. Actualizar el sistema prepara una copia de Aetheris y la comprueba. Esa copia recupera el escritorio y sus ajustes. No revierte los paquetes instalados.
3. Autoriza Pacman en el diálogo de Polkit. Aetheris no solicita ni guarda la contraseña. Pacman sincroniza los repositorios y calcula la actualización completa. Revisa la lista definitiva y las preguntas antes de confirmar. Puedes aceptar el proveedor propuesto o cancelar cuando haya varias opciones.
4. Si cierras Ajustes, vuelve a Actualizaciones para ver el registro y las preguntas. Las confirmaciones caducan en 30 minutos. Mantén iniciada la sesión y evita reiniciar mientras se instalan paquetes. Si cancelas después de la sincronización, vuelve a completar la actualización de Arch antes de instalar otros paquetes.

## AUR

Usa Consultar AUR. Al aceptar se envían a aur.archlinux.org los nombres de los paquetes externos instalados, salvo Aetheris y Caelestia. Solo se comparan versiones publicadas. Una revisión nueva de una rama Git sin cambio de versión en AUR no aparecerá.

Selecciona cada paquete pendiente. Aetheris vuelve a comprobar Arch y pide terminar primero las actualizaciones oficiales. Revisa la versión, el PKGBUILD y los archivos adjuntos. Si faltan dependencias disponibles en los repositorios, puedes revisar su instalación con Pacman y repetir la consulta. Las dependencias exclusivas de AUR requieren revisión aparte.

La descarga y la verificación se ejecutan sin privilegios con red en un entorno temporal. La compilación se ejecuta sin red. Se limita el trabajo a cuatro CPU equivalentes, 8 GiB de memoria y 90 minutos de compilación. Ajustes comprueba nombre y versión y muestra la huella SHA-256 del paquete. Se entrega a Pacman una copia sellada de hasta 1 GiB. Las recetas con subdirectorios, enlaces, archivos binarios, más de 64 archivos o más de 128 KiB de texto y los paquetes que requieren claves adicionales o descargas durante la compilación pueden necesitar intervención manual.

El código de AUR lo aporta la comunidad. La revisión de archivos y la huella no demuestran que un paquete sea seguro. Los scripts de instalación pueden ejecutarse con permisos de administrador. Cancela si tienes dudas. No hay instalaciones automáticas.

## Verificación

`./tests/test-actualizaciones` comprueba exclusión de operaciones, caducidad de la lista, preguntas fragmentadas, compilación aislada de una receta local, comprobación del paquete, sellado y cancelación ante Pacman con una base temporal. Usa la sesión de usuario de systemd y fakeroot. `./tests/test-consultas` comprueba versiones simuladas y exclusiones. `./tests/test-ventanas` comprueba los ajustes, la sintaxis de Hyprland y los eventos de ratón simulados.

Referencias de [Pacman](https://man.archlinux.org/man/pacman.8.en), [Polkit](https://man.archlinux.org/man/pkexec.1.en), [AUR](https://wiki.archlinux.org/title/Arch_User_Repository) y [Hyprland](https://wiki.hypr.land/configuring/core/binds/devices/mouse/).
