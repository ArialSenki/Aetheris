# Aetheris · No ejecuta fastfetch ni sustituye Starship o los alias del usuario.
function aetheris-ayuda --description 'Ver los atajos de la terminal de Aetheris'
    printf '\n  %s\n\n' 'Aetheris · Terminal'
    printf '  %-24s %s\n' 'Ctrl + Mayús + C / V' 'Copiar o pegar' \
        'Ctrl + Mayús + F' 'Buscar en el historial visible' \
        'Ctrl + Mayús + O' 'Abrir un enlace' \
        'Ctrl + Mayús + Y' 'Copiar un enlace' \
        'Ctrl + Mayús + Inicio' 'Ir al principio del historial' \
        'Ctrl + Mayús + Fin' 'Volver al final' \
        'Ctrl + más / menos' 'Cambiar el tamaño de letra' \
        'Ctrl + 0' 'Restablecer el tamaño de letra' \
        'Ctrl + R' 'Buscar un comando anterior' \
        'Super + T' 'Abrir otra terminal' \
        'Super + I' 'Abrir ajustes'
    printf '\n'
end

function fish_title
    # El título excluye los argumentos del comando y los caracteres de control.
    set -l directory (prompt_pwd -d 1 -D 1 | string replace -ar '[[:cntrl:]]' '')
    printf 'Aetheris · %s' "$directory"
end

function fish_greeting
    if not set -q NO_COLOR; and test "$TERM" != dumb
        set -l palette "$HOME/.local/state/aetheris/sequences.txt"
        if test -r "$palette"
            string collect -N < "$palette" | read -z colors
            printf '%s' "$colors"
        end
        set_color -o brcyan
    end
    printf '  ✦  Aetheris'
    if not set -q NO_COLOR; and test "$TERM" != dumb
        set_color normal
    end
    if test "$COLUMNS" -ge 47
        printf '   ·   %s@%s' "$USER" (prompt_hostname)
    end
    printf '\n'
    if test "$COLUMNS" -ge 64
        printf '     %s\n' 'Super + I  Ajustes    ·    aetheris-ayuda  Atajos'
    end
    printf '\n'
end
