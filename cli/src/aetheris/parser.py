import argparse

from aetheris.subcommands import (
    clipboard,
    emoji,
    record,
    resizer,
    scheme,
    screenshot,
    shell,
    toggle,
    wallpaper,
)
from aetheris.utils.paths import wallpapers_dir
from aetheris.utils.scheme import get_scheme_names, scheme_variants
from aetheris.utils.wallpaper import get_wallpaper


class HelpFormatter(argparse.HelpFormatter):
    """Traduce los encabezados que argparse deja en inglés sin catálogo de Python."""

    def start_section(self, heading: str | None) -> None:
        labels = {"options": "opciones", "positional arguments": "argumentos"}
        super().start_section(labels.get(heading, heading))

    def add_usage(self, usage, actions, groups, prefix=None) -> None:
        super().add_usage(usage, actions, groups, "uso: " if prefix is None else prefix)


class Parser(argparse.ArgumentParser):
    def __init__(self, **kwargs):
        super().__init__(**kwargs, formatter_class=HelpFormatter, add_help=False)
        self.add_argument("-h", "--help", action="help", help="muestra esta ayuda y sale")


def parse_args() -> tuple[argparse.ArgumentParser, argparse.Namespace]:
    parser = Parser(prog="aetheris", description="Control de Aetheris Desktop")
    parser.add_argument("-v", "--version", action="store_true", help="muestra la versión instalada")

    # Add subcommand parsers
    command_parser = parser.add_subparsers(
        title="órdenes", description="Órdenes disponibles", metavar="ORDEN", help="orden que se va a ejecutar"
    )

    # Create parser for shell opts
    shell_parser = command_parser.add_parser("shell", help="inicia Aetheris o envía una orden al escritorio")
    shell_parser.set_defaults(cls=shell.Command)
    shell_parser.add_argument("message", nargs="*", help="orden que se enviará al escritorio")
    shell_parser.add_argument("-d", "--daemon", action="store_true", help="inicia Aetheris en segundo plano")
    shell_parser.add_argument("-r", "--restart", action="store_true", help="reinicia Aetheris")
    shell_parser.add_argument("-s", "--show", action="store_true", help="muestra todas las órdenes IPC")
    shell_parser.add_argument("-l", "--log", action="store_true", help="muestra el registro de Aetheris")
    shell_parser.add_argument("-k", "--kill", action="store_true", help="detiene Aetheris")
    shell_parser.add_argument("--log-rules", metavar="RULES", help="reglas de registro")

    # Create parser for toggle opts
    toggle_parser = command_parser.add_parser("toggle", help="muestra u oculta un espacio de trabajo especial")
    toggle_parser.set_defaults(cls=toggle.Command)
    toggle_parser.add_argument("workspace", help="espacio de trabajo que se va a alternar")

    # Create parser for scheme opts
    scheme_parser = command_parser.add_parser("scheme", help="gestiona la paleta de colores")
    scheme_command_parser = scheme_parser.add_subparsers(title="órdenes")

    list_parser = scheme_command_parser.add_parser("list", help="enumera las paletas disponibles")
    list_parser.set_defaults(cls=scheme.List)
    list_parser.add_argument("-n", "--names", action="store_true", help="muestra los nombres de las paletas")
    list_parser.add_argument("-f", "--flavours", action="store_true", help="muestra los estilos de color")
    list_parser.add_argument("-m", "--modes", action="store_true", help="muestra los modos de color")
    list_parser.add_argument("-v", "--variants", action="store_true", help="muestra las variantes")

    get_parser = scheme_command_parser.add_parser("get", help="consulta las propiedades de la paleta")
    get_parser.set_defaults(cls=scheme.Get)
    get_parser.add_argument("-n", "--name", action="store_true", help="muestra el nombre de la paleta actual")
    get_parser.add_argument("-f", "--flavour", action="store_true", help="muestra el estilo de color actual")
    get_parser.add_argument("-m", "--mode", action="store_true", help="muestra el modo de color actual")
    get_parser.add_argument("-v", "--variant", action="store_true", help="muestra la variante actual")

    set_parser = scheme_command_parser.add_parser("set", help="cambia la paleta actual")
    set_parser.set_defaults(cls=scheme.Set)
    set_parser.add_argument("--notify", action="store_true", help="envía una notificación en caso de error")
    set_parser.add_argument("-r", "--random", action="store_true", help="elige una paleta al azar")
    set_parser.add_argument("-n", "--name", choices=get_scheme_names(), help="nombre de la nueva paleta")
    set_parser.add_argument("-f", "--flavour", help="estilo de color")
    set_parser.add_argument("-m", "--mode", choices=["dark", "light"], help="modo de color")
    set_parser.add_argument("-v", "--variant", choices=scheme_variants, help="variante de la paleta")

    # Create parser for screenshot opts
    screenshot_parser = command_parser.add_parser("screenshot", help="captura la pantalla")
    screenshot_parser.set_defaults(cls=screenshot.Command)
    screenshot_parser.add_argument("-r", "--region", nargs="?", const="slurp", help="captura una zona de la pantalla")
    screenshot_parser.add_argument(
        "-f", "--freeze", action="store_true", help="congela la pantalla al seleccionar una zona"
    )

    # Create parser for record opts
    record_parser = command_parser.add_parser("record", help="inicia una grabación de pantalla")
    record_parser.set_defaults(cls=record.Command)
    record_target = record_parser.add_mutually_exclusive_group()
    record_target.add_argument("--monitor", help="nombre de la pantalla que se va a grabar")
    record_target.add_argument("-r", "--region", nargs="?", const="slurp", help="graba una zona de la pantalla")
    record_parser.add_argument("-s", "--sound", action="store_true", help="incluye el sonido")
    record_action = record_parser.add_mutually_exclusive_group()
    record_action.add_argument("--status", action="store_true", help="consulta el estado de la grabación de Aetheris")
    record_action.add_argument("--start", action="store_true", help="inicia solo si no existe otra grabación de Aetheris")
    record_action.add_argument("--stop", action="store_true", help="finaliza solo una grabación de Aetheris")
    record_action.add_argument("-p", "--pause", action="store_true", help="pausa o reanuda la grabación")
    record_parser.add_argument("-c", "--clipboard", action="store_true", help="copia la ruta de la grabación al portapapeles")

    # Create parser for clipboard opts
    clipboard_parser = command_parser.add_parser("clipboard", help="abre el historial del portapapeles")
    clipboard_parser.set_defaults(cls=clipboard.Command)
    clipboard_parser.add_argument("-d", "--delete", action="store_true", help="elimina elementos del historial del portapapeles")

    # Create parser for emoji opts
    emoji_parser = command_parser.add_parser("emoji", help="gestiona emojis y símbolos")
    emoji_parser.set_defaults(cls=emoji.Command)
    emoji_parser.add_argument("-p", "--picker", action="store_true", help="abre el selector de emojis y símbolos")
    emoji_parser.add_argument("-f", "--fetch", action="store_true", help="descarga el catálogo de emojis y símbolos")

    # Create parser for wallpaper opts
    wallpaper_parser = command_parser.add_parser("wallpaper", help="gestiona el fondo de pantalla")
    wallpaper_parser.set_defaults(cls=wallpaper.Command)
    wallpaper_parser.add_argument(
        "-p", "--print", nargs="?", const=get_wallpaper(), metavar="PATH", help="muestra la paleta de un fondo de pantalla"
    )
    wallpaper_parser.add_argument(
        "-r", "--random", nargs="?", const=wallpapers_dir, metavar="DIR", help="elige un fondo de pantalla al azar"
    )
    wallpaper_parser.add_argument("-f", "--file", help="ruta del nuevo fondo de pantalla")
    wallpaper_parser.add_argument("-n", "--no-filter", action="store_true", help="omite el filtro de tamaño")
    wallpaper_parser.add_argument(
        "-t",
        "--threshold",
        default=0.8,
        help="proporción mínima de la imagen respecto a la pantalla de mayor tamaño",
    )
    wallpaper_parser.add_argument(
        "-N",
        "--no-smart",
        action="store_true",
        help="mantiene el modo de color al cambiar el fondo de pantalla",
    )

    # Create parser for resizer opts
    resizer_parser = command_parser.add_parser("resizer", help="ajusta el tamaño de las ventanas")
    resizer_parser.set_defaults(cls=resizer.Command)
    resizer_parser.add_argument("-d", "--daemon", action="store_true", help="inicia el servicio de ajuste de ventanas")
    resizer_parser.add_argument(
        "pattern",
        nargs="?",
        help="patrón de ventana (active para la actual, pip para el modo de ventana flotante)",
    )
    resizer_parser.add_argument(
        "match_type",
        nargs="?",
        metavar="match_type",
        choices=["titleContains", "titleExact", "titleRegex", "initialTitle"],
        help="tipo de coincidencia (titleContains, titleExact, titleRegex, initialTitle)",
    )
    resizer_parser.add_argument("width", nargs="?", help="ancho de destino")
    resizer_parser.add_argument("height", nargs="?", help="alto de destino")
    resizer_parser.add_argument("actions", nargs="?", help="acciones separadas por comas (float,center,pip)")

    return parser, parser.parse_args()
