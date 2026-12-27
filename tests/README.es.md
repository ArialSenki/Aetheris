# Pruebas

[English](README.md) · **Español**

Ejecuta los comandos desde la raíz después de compilar. El lanzador acepta nombres concretos y termina con un resumen de los fallos.

```bash
./tests/ejecutar
./tests/ejecutar test-ventanas test-selector test-organizador
./tests/ejecutar test-logo test-acerca test-eter
./tests/ejecutar --todas
```

La primera orden recorre una selección breve. La última incluye las pruebas de integración que requieren dependencias adicionales. Cada archivo se ejecuta en su propio proceso, con un límite de 150 segundos. El lanzador devuelve un código de error si alguna prueba falla.

- **Interfaz**. Los ensayos QML usan copias temporales y módulos de `stage/lib/qt6/qml`. Algunas pruebas necesitan Wayland. `test-ui --live` es un diagnóstico opcional de la sesión activa y queda fuera del recorrido automático.
- **Ventanas**. Los eventos de Hyprland se simulan en Lua. Si existe un perfil local de Aetheris, también se verifica una copia de su configuración.
- **Actualizaciones**. Se construye una receta local y se cancela la transacción de Pacman en una raíz temporal. Se necesita una sesión de systemd de usuario.
- **Acceso y red**. Las pruebas usan datos de ejemplo. Para comprobar un cambio visual del bloqueo, empieza por `test-bloqueo-visual`.

Si informas de un error, incluye el comando, el mensaje, las versiones de Hyprland y Quickshell y los pasos mínimos para repetirlo. Revisa antes el registro y retira nombres de redes, rutas personales y datos de cuentas.
