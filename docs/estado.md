# Camino a la primera versión estable

[English](status.md) · **Español**

**1.0.0-rc2 · En desarrollo · 80 % estimado**

El objetivo es que otra persona pueda instalar Aetheris en Arch, usarlo a diario y recuperar su sesión si una actualización sale mal. El escritorio ya se usa a diario en el equipo de desarrollo. Repetir esa experiencia en un equipo distinto es la parte que aún requiere más trabajo.

## Cómo calculamos el avance

Repartimos cien puntos entre cinco áreas según su peso en la primera versión estable. La valoración es orientativa. Las pruebas ayudan a revisarla, pero el porcentaje de pruebas superadas mide otra cosa.

| Área | Avance | Qué queda por comprobar o terminar |
| --- | ---: | --- |
| Interfaz, temas e idioma | 23 de 25 | Revisar textos largos, contraste y animaciones con otras escalas. |
| Ventanas y pantallas | 21 de 25 | Ampliar las pruebas con escalas mixtas, reconexión de monitores y juegos a pantalla completa. |
| Sesión, actualizaciones y recuperación | 17 de 20 | Ensayar fallos de actualización y recuperación en una segunda instalación. |
| Compilación, documentación y pruebas | 13 de 15 | Automatizar la verificación en un entorno limpio y publicar la matriz de versiones compatibles. |
| Instalación y distribución | 6 de 15 | Crear un perfil inicial independiente, probar la retirada y preparar paquetes reproducibles. |
| **Total** | **80 de 100** | **La versión estable sigue pendiente.** |

## Cuándo daremos el paso

- [ ] Instalar y retirar Aetheris en una cuenta nueva sin copiar archivos de otro usuario.
- [ ] Validar el acceso, el bloqueo y la recuperación en un entorno de prueba con una vía de retorno comprobada.
- [ ] Probar una actualización y una restauración con datos de prueba, también cuando falta un archivo.
- [ ] Publicar resultados con una y dos pantallas, distintas escalas y más de una combinación de GPU y controladores.
- [ ] Repetir la compilación y las pruebas desde una copia limpia de la versión que se vaya a distribuir.

Los puntos expresan una estimación del trabajo funcional. El tiempo que lleve el último tramo dependerá de los problemas que aparezcan en esas pruebas.
