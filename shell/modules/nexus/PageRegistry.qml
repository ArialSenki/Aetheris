pragma Singleton

import QtQuick
import Caelestia.I18n

QtObject {
    id: root

    // Component IDs are stable for IPC and stored preferences. Only this order
    // controls the sidebar, keyboard traversal and direction of page transitions.
    readonly property var order: [5, 4, 3, 1, 2, 0, 14, 7, 6, 8, 9, 10, 12, 13, 11]

    function clean(t) {
        return t.toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "")
            .replace(/wi[\s\u2010-\u2015-]*fi/g, "wifi").replace(/[-+\u2010-\u2015]+/g, " ")
            .replace(/\b\d+(?:[.,]\d+)?\s*(?:hz|hercios)\b/g, "hz")
            .replace(/\b\d{3,5}\s*[x×]\s*\d{3,5}\b/g, "resolucion")
            .replace(/\s+/g, " ").trim();
    }

    // Rebuild only when the translated labels or categories change.
    readonly property var searchIndex: pages.map(p => ({
        name: clean(p.label),
        text: clean([p.label, p.description, p.group, p.keywords].join(" "))
    }))

    function search(query) {
        const input = clean(query);
        if (!input) return order;
        const words = input.split(" ").filter(w => !["de","del","el","la","los","las","y","en"].includes(w));
        if (!words.length) return order;
        const direct = [];
        const related = [];
        for (const i of order) {
            const row = searchIndex[i];
            if (row.name.startsWith(input))
                direct.push(i);
            else if (words.every(w => row.text.includes(w)))
                related.push(i);
        }
        return direct.concat(related);
    }

    readonly property list<var> pages: [
        // Appearance
        {
            label: Tr.tr("Wallpaper & style"),
            icon: "palette",
            description: Tr.tr("Wallpaper, fonts, colours"),
            category: "appearance",
            group: "Escritorio",
            keywords: "tema fondo estilo fondos apariencia oscuro claro paleta wallpaper colores fuente fuentes tipografia acento color esquema matiz contraste opacidad transparencia animaciones tamaño texto reloj escritorio widgets accesos directos bloqueo privacidad"
        },

        // Connectivity
        {
            label: Tr.tr("Network"),
            icon: "wifi",
            description: Tr.tr("Wi-Fi, ethernet, VPN"),
            category: "connectivity",
            group: "Conexiones",
            keywords: "wifi wi-fi redes internet vpn ethernet conexion dns inalambrica ip ipv4 mascara puerta enlace contraseña clave redes guardadas hotspot compartir"
        },
        {
            label: "Bluetooth",
            icon: "devices_other",
            description: "Dispositivos y vinculación",
            category: "connectivity",
            group: "Conexiones",
            keywords: "bluetooth auriculares raton buscar detectar escanear dispositivos conectar emparejar auricular cascos",
            noFill: true
        },
        {
            label: Tr.tr("Audio"),
            icon: "volume_up",
            description: Tr.tr("App volumes, sound devices"),
            category: "connectivity",
            group: "Dispositivos",
            keywords: "sonido audio volumen microfono altavoz salida entrada mezclador silenciar limite amplificacion altavoces cascos auricular"
        },

        // System
        {
            label: "Pantalla",
            icon: "monitor",
            description: "Monitores, resolución y frecuencia",
            category: "system",
            group: "Dispositivos",
            keywords: "pantalla brillo monitor hz hercios frecuencia refresco escala resolucion orientacion vrr externo 240 144 120 60 165 hdmi girar pantallas monitores principal identificar posicion alinear conectar portatil duplicar orden distribucion imagen adaptativa displayport"
        },
        {
            label: "Inicio",
            icon: "home",
            description: "Controles rápidos y energía",
            category: "home",
            group: "",
            keywords: "inicio energia bateria rendimiento ahorro equilibrado perfil cargador brillo volumen silenciar carga adaptador no molestar silencio dnd concentracion"
        },
        {
            label: "Atajos de teclado",
            icon: "keyboard",
            description: "Aplicaciones, ventanas y capturas",
            category: "shell",
            group: "Escritorio",
            keywords: "atajos teclado teclas combinaciones super inicio sesion bloqueo grabar captura i rapidas hotkeys"
        },

        // Shell
        {
            label: Tr.tr("Panels"),
            icon: "dock_to_bottom",
            description: "Barra de tareas, lanzador y widgets",
            category: "shell",
            group: "Escritorio",
            keywords: "paneles barra tareas inicio menu inicio pestañas categorias temas variantes calculadora acciones fondos super anclar ancladas accesos sugerencias aplicaciones favoritas lanzador widgets escritorio bandeja reloj laterales espacios lateral osd indicador monitores pantallas bateria volumen iconos notificaciones taskbar dock orden visibilidad por monitor rueda posicion lado derecha izquierda opacidad transparencia ancho ocultar automatico bordes vista previa"
        },
        {
            label: Tr.tr("Apps"),
            icon: "apps",
            description: Tr.tr("Default apps, favourites, hidden apps"),
            category: "shell",
            group: "Preferencias",
            keywords: "apps aplicaciones favoritas ocultas terminal predeterminadas programas biblioteca buscar navegador gestor archivos"
        },
        {
            label: Tr.tr("Services"),
            icon: "build",
            description: "Notificaciones, multimedia y sensores",
            category: "shell",
            group: "Preferencias",
            keywords: "servicios notificaciones avisos letras musica sensores gpu cpu temperatura alerta uso memoria"
        },
        {
            label: Tr.tr("Language & region"),
            icon: "globe",
            description: Tr.tr("UI language, weather location, display units"),
            category: "shell",
            group: "Preferencias",
            keywords: "idioma region español espanol lenguaje hora reloj unidades fecha ubicacion calendario clima ciudad pronostico meteorologia tiempo formato 12 24 horas"
        },

        // About
        {
            label: Tr.tr("About"),
            icon: "info",
            description: Tr.tr("System information, credits"),
            category: "about",
            group: "Sistema",
            keywords: "acerca version versiones software diagnostico copiar sistema equipo kernel modelo informacion distribucion aetheris caelestia bios firmware linux"
        },
        {
            label: "Actualizaciones",
            icon: "system_update_alt",
            description: "Arch Linux y Aetheris",
            category: "maintenance",
            group: "Sistema",
            keywords: "actualizar actualizaciones sistema arch aur paquetes buscar versiones repositorios pacman software versiones mantenimiento update aetheris archlinux"
        },
        {
            label: "Copias de seguridad",
            icon: "backup",
            description: "Guardar y recuperar ajustes",
            category: "maintenance",
            group: "Sistema",
            keywords: "copia guardar recuperar restaurar respaldo backup historial filtrar automaticas diarias semanales programar mantenimiento seguridad copias programadas ajustes restauracion"
        },
        {
            label: "Ventanas",
            icon: "select_window",
            description: "Original, Windows, combinado y Alt + Tab",
            category: "shell",
            group: "Escritorio",
            keywords: "fps segundo plano juegos rendimiento limite limitar mangohud proton retardo espera fundido restaurar cerrar alt tab selector ventanas minimizar maximizar cerrar botones iconos compactos controles barra titulo distribuciones tercios cuartos windows original combinado prioridad frente bordes esquinas ajustar sugerir mitad dividir separación divisor reparto ancho 50/50 pantalla pareja encajar arrastrar mosaico flotante flotantes ordenar pestañas movimiento redimensionar foco raton teclado bordes"
        },
    ]
}
