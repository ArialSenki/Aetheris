set -l seen '__fish_seen_subcommand_from'
set -l has_opt '__fish_contains_opt'

set -l commands shell toggle scheme screenshot record clipboard emoji wallpaper resizer
set -l not_seen "not $seen $commands"

# Disable file completions
complete -c aetheris -f

# Add help for any command
complete -c aetheris -s 'h' -l 'help' -d 'Mostrar ayuda'

# Subcommands
complete -c aetheris -n $not_seen -a 'shell' -d 'Iniciar Aetheris o enviar una orden'
complete -c aetheris -n $not_seen -a 'toggle' -d 'Mostrar u ocultar un espacio de trabajo especial'
complete -c aetheris -n $not_seen -a 'scheme' -d 'Gestionar la paleta'
complete -c aetheris -n $not_seen -a 'screenshot' -d 'Capturar la pantalla'
complete -c aetheris -n $not_seen -a 'record' -d 'Grabar la pantalla'
complete -c aetheris -n $not_seen -a 'clipboard' -d 'Abrir el historial del portapapeles'
complete -c aetheris -n $not_seen -a 'emoji' -d 'Gestionar emojis y símbolos'
complete -c aetheris -n $not_seen -a 'wallpaper' -d 'Gestionar el fondo de pantalla'
complete -c aetheris -n $not_seen -a 'resizer' -d 'Ajustar el tamaño de las ventanas'

# Shell
set -l commands mpris drawers wallpaper notifs nexus
set -l not_seen "$seen shell && not $seen $commands"
complete -c aetheris -n $not_seen -s 'd' -l 'daemon' -d 'Iniciar Aetheris en segundo plano'
complete -c aetheris -n $not_seen -s 'r' -l 'restart' -d 'Reiniciar Aetheris'
complete -c aetheris -n $not_seen -s 's' -l 'show' -d 'Mostrar las órdenes IPC'
complete -c aetheris -n $not_seen -s 'l' -l 'log' -d 'Mostrar el registro de Aetheris'
complete -c aetheris -n $not_seen -l 'log-rules' -d 'Reglas de registro'
complete -c aetheris -n $not_seen -a 'mpris' -d 'Control multimedia'
complete -c aetheris -n $not_seen -a 'drawers' -d 'Mostrar u ocultar paneles'
complete -c aetheris -n $not_seen -a 'wallpaper' -d 'Control interno del fondo de pantalla'
complete -c aetheris -n $not_seen -a 'notifs' -d 'Gestionar notificaciones'

complete -c aetheris -n $not_seen -a 'nexus' -d 'Abrir los ajustes de Aetheris'
set -l commands open display updates backups
set -l not_seen "$seen shell && $seen nexus && not $seen $commands"
complete -c aetheris -n $not_seen -a 'open' -d 'Abrir ajustes'
complete -c aetheris -n $not_seen -a 'display' -d 'Pantalla'
complete -c aetheris -n $not_seen -a 'updates' -d 'Actualizaciones'
complete -c aetheris -n $not_seen -a 'backups' -d 'Copias de seguridad'

set -l commands getActive play pause playPause stop next previous list
set -l not_seen "$seen shell && $seen mpris && not $seen $commands"
complete -c aetheris -n $not_seen -a 'play' -d 'Reproducir'
complete -c aetheris -n $not_seen -a 'pause' -d 'Pausar'
complete -c aetheris -n $not_seen -a 'playPause' -d 'Reproducir o pausar'
complete -c aetheris -n $not_seen -a 'next' -d 'Pista siguiente'
complete -c aetheris -n $not_seen -a 'previous' -d 'Pista anterior'
complete -c aetheris -n $not_seen -a 'stop' -d 'Detener'
complete -c aetheris -n $not_seen -a 'list' -d 'Enumerar reproductores'
complete -c aetheris -n $not_seen -a 'getActive' -d 'Consultar el reproductor MPRIS activo'

set -l commands trackTitle trackArtist trackAlbum position length identity
set -l not_seen "$seen shell && $seen mpris && $seen getActive && not $seen $commands"
complete -c aetheris -n $not_seen -a 'trackTitle' -d 'Título'
complete -c aetheris -n $not_seen -a 'trackArtist' -d 'Artista'
complete -c aetheris -n $not_seen -a 'trackAlbum' -d 'Álbum'
complete -c aetheris -n $not_seen -a 'position' -d 'Posición'
complete -c aetheris -n $not_seen -a 'length' -d 'Duración'
complete -c aetheris -n $not_seen -a 'identity' -d 'Identificador del reproductor'

set -l commands list toggle
set -l not_seen "$seen shell && $seen drawers && not $seen $commands"
complete -c aetheris -n $not_seen -a 'list' -d 'Enumerar paneles'
complete -c aetheris -n $not_seen -a 'toggle' -d 'Mostrar u ocultar un panel'

set -l commands (aetheris shell drawers list 2> /dev/null)
complete -c aetheris -n "$seen shell && $seen drawers && $seen toggle && not $seen $commands" -a "$commands" -d 'Panel'

set -l commands list get set
set -l not_seen "$seen shell && $seen wallpaper && not $seen $commands"
complete -c aetheris -n $not_seen -a 'list' -d 'Enumerar fondos de pantalla'
complete -c aetheris -n $not_seen -a 'get' -d 'Consultar la ruta del fondo actual'
complete -c aetheris -n $not_seen -a 'set' -d 'Cambiar el fondo de pantalla'
complete -c aetheris -n "$seen shell && $seen wallpaper && $seen set" -F

complete -c aetheris -n "$seen shell && $seen notifs && not $seen clear" -a 'clear' -d 'Cerrar notificaciones emergentes'

# Toggles
set -l commands communication music specialws sysmon todo
complete -c aetheris -n "$seen toggle && not $seen drawers && not $seen $commands" -a "$commands" -d 'Alternar'

# Scheme
set -l commands list get set
set -l not_seen "$seen scheme && not $seen $commands"
complete -c aetheris -n $not_seen -a 'list' -d 'Enumerar paletas disponibles'
complete -c aetheris -n $not_seen -a 'get' -d 'Consultar propiedades de la paleta'
complete -c aetheris -n $not_seen -a 'set' -d 'Cambiar la paleta actual'

complete -c aetheris -n "$seen scheme && $seen list" -s 'n' -l 'names' -d 'Enumerar nombres de paletas'
complete -c aetheris -n "$seen scheme && $seen list" -s 'f' -l 'flavours' -d 'Enumerar estilos de color'
complete -c aetheris -n "$seen scheme && $seen list" -s 'm' -l 'modes' -d 'Enumerar modos de color'
complete -c aetheris -n "$seen scheme && $seen list" -s 'v' -l 'variants' -d 'Enumerar variantes de la paleta'

complete -c aetheris -n "$seen scheme && $seen get" -s 'n' -l 'name' -d 'Consultar el nombre de la paleta'
complete -c aetheris -n "$seen scheme && $seen get" -s 'f' -l 'flavour' -d 'Consultar el estilo de color'
complete -c aetheris -n "$seen scheme && $seen get" -s 'm' -l 'mode' -d 'Consultar el modo de color'
complete -c aetheris -n "$seen scheme && $seen get" -s 'v' -l 'variant' -d 'Consultar la variante'

complete -c aetheris -n "$seen scheme && $seen set" -l 'notify' -d 'Notificar errores'
complete -c aetheris -n "$seen scheme && $seen set" -s 'r' -l 'random' -d 'Elegir una paleta al azar'
complete -c aetheris -n "$seen scheme && $seen set" -s 'n' -l 'name' -d 'Elegir paleta' -a "$(aetheris scheme list -n)" -r
complete -c aetheris -n "$seen scheme && $seen set" -s 'f' -l 'flavour' -d 'Elegir estilo de color' -a "$(aetheris scheme list -f)" -r
complete -c aetheris -n "$seen scheme && $seen set" -s 'm' -l 'mode' -d 'Elegir modo de color' -a "$(aetheris scheme list -m)" -r
complete -c aetheris -n "$seen scheme && $seen set" -s 'v' -l 'variant' -d 'Elegir variante' -a "$(aetheris scheme list -v)" -r

# Screenshot
complete -c aetheris -n "$seen screenshot" -s 'r' -l 'region' -d 'Capturar una zona'
complete -c aetheris -n "$seen screenshot" -s 'f' -l 'freeze' -d 'Congelar al seleccionar una zona'

# Record
complete -c aetheris -n "$seen record" -s 'r' -l 'region' -d 'Grabar una zona'
complete -c aetheris -n "$seen record" -s 's' -l 'sound' -d 'Grabar sonido'
complete -c aetheris -n "$seen record" -s 'c' -l 'clipboard' -d 'Copiar la ruta de la grabación al portapapeles'

# Clipboard
complete -c aetheris -n "$seen clipboard" -s 'd' -l 'delete' -d 'Eliminar del historial del portapapeles'

# Wallpaper
complete -c aetheris -n "$seen wallpaper" -s 'p' -l 'print' -d 'Mostrar la paleta del fondo de pantalla' -rF
complete -c aetheris -n "$seen wallpaper" -s 'r' -l 'random' -d 'Elegir un fondo de pantalla al azar' -rF
complete -c aetheris -n "$seen wallpaper" -s 'f' -l 'file' -d 'Archivo del nuevo fondo' -rF
complete -c aetheris -n "$seen wallpaper" -s 'n' -l 'no-filter' -d 'Omitir el filtro de tamaño'
complete -c aetheris -n "$seen wallpaper" -s 't' -l 'threshold' -d 'Umbral del filtro de tamaño' -r
complete -c aetheris -n "$seen wallpaper" -s 'N' -l 'no-smart' -d 'Desactivar el ajuste automático del modo de color'

# Emoji
complete -c aetheris -n "$seen emoji" -s 'p' -l 'picker' -d 'Seleccionar emojis y símbolos'
complete -c aetheris -n "$seen emoji" -s 'f' -l 'fetch' -d 'Descargar emojis y símbolos'

# Resizer
complete -c aetheris -n "$seen resizer" -s 'd' -l 'daemon' -d 'Iniciar en segundo plano'
complete -c aetheris -n "$seen resizer" -a 'pip' -d 'Modo de ventana flotante'
complete -c aetheris -n "$seen resizer" -a 'active' -d 'Seleccionar ventana activa'

# Install (component flags come from the manifest, so are not completed statically)

# Update
