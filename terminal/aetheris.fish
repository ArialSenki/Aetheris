# Solo nuevas terminales interactivas locales de la sesión Aetheris.
if status is-interactive; and set -q AETHERIS_SESSION; and not set -q SSH_TTY; and test -r "$HOME/.config/aetheris/terminal/perfil.fish"
    source "$HOME/.config/aetheris/terminal/perfil.fish"
end
