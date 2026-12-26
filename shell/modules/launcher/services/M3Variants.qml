pragma Singleton

import QtQuick
import Quickshell
import Caelestia.Config
import Caelestia.I18n
import qs.services
import qs.utils
import qs.modules.launcher

Searcher {
    id: root

    function transformSearch(search: string): string {
        return search.slice((GlobalConfig.launcher.actionPrefix + "variant ").length)
            .toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "").trim();
    }

    key: "keywords"
    list: [
        Variant {
            variant: "vibrant"
            icon: "sentiment_very_dissatisfied"
            name: Tr.trCtx("Vibrant", "M3 scheme variant name")
            description: Tr.tr("A high chroma palette. The primary palette's chroma is at maximum.")
        },
        Variant {
            variant: "tonalspot"
            icon: "android"
            name: Tr.trCtx("Tonal Spot", "M3 scheme variant name")
            description: Tr.tr("Default for Material theme colours. A pastel palette with a low chroma.")
        },
        Variant {
            variant: "expressive"
            icon: "compare_arrows"
            name: Tr.trCtx("Expressive", "M3 scheme variant name")
            description: Tr.tr("A medium chroma palette. The primary palette's hue is different from the seed colour, for variety.")
        },
        Variant {
            variant: "fidelity"
            icon: "compare"
            name: Tr.trCtx("Fidelity", "M3 scheme variant name")
            description: Tr.tr("Matches the seed colour, even if the seed colour is very bright (high chroma).")
        },
        Variant {
            variant: "content"
            icon: "sentiment_calm"
            name: Tr.trCtx("Content", "M3 scheme variant name")
            description: Tr.tr("Almost identical to fidelity.")
        },
        Variant {
            variant: "fruitsalad"
            icon: "nutrition"
            name: Tr.trCtx("Fruit Salad", "M3 scheme variant name")
            description: Tr.tr("A playful theme - the seed colour's hue does not appear in the theme.")
        },
        Variant {
            variant: "rainbow"
            icon: "looks"
            name: Tr.trCtx("Rainbow", "M3 scheme variant name")
            description: Tr.tr("A playful theme - the seed colour's hue does not appear in the theme.")
        },
        Variant {
            variant: "neutral"
            icon: "contrast"
            name: Tr.trCtx("Neutral", "M3 scheme variant name")
            description: Tr.tr("Close to greyscale, a hint of chroma.")
        },
        Variant {
            variant: "monochrome"
            icon: "filter_b_and_w"
            name: Tr.trCtx("Monochrome", "M3 scheme variant name")
            description: Tr.tr("All colours are greyscale, no chroma.")
        }
    ]
    useFuzzy: GlobalConfig.launcher.useFuzzy.variants

    component Variant: QtObject {
        required property string variant
        required property string icon
        required property string name
        required property string description

        readonly property string keywords: [name.normalize("NFD").replace(/[\u0300-\u036f]/g, ""), variant,
            variant === "tonalspot" ? "tonal spot" : variant === "fruitsalad" ? "fruit salad" : ""].join(" ")
        readonly property bool dynamic: Colours.scheme === "dynamic"
        readonly property bool selected: dynamic && variant === Schemes.currentVariant

        function onClicked(list: AppList): void {
            if (!list?.enabled || !list.screenState?.launcher || list.displayText !== list.search.text || !Actions.supports("variant"))
                return;
            list.screenState.launcher = false;
            if (selected)
                return;
            // A fixed palette ignores the Material variant. Explicitly apply it
            // to the wallpaper palette while preserving the original theme files.
            const args = dynamic ? [] : ["-n", "dynamic", "-f", "default"];
            Quickshell.execDetached(["aetheris", "scheme", "set", "--notify", ...args, "-v", variant]);
        }
    }
}
