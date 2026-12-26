pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.components.controls
import qs.services
import qs.modules.nexus.common

// Wi-Fi and Ethernet share validation, pending state and network-safe saves.
ColumnLayout {
    id: root

    required property string profile
    property bool byUuid: false
    property int generation: 0
    property bool initialized: false
    property var original: null
    property bool saving: false
    property string ipMethod: "auto"
    property string notice
    property bool failed: false
    readonly property bool editable: !!original && !original.multipleAddresses && ["auto", "auto-dns", "manual"].includes(original.method)
    readonly property bool showDnsSettings: editable && (ipMethod === "manual" || ipMethod === "auto-dns")
    readonly property bool changed: editable && (ipMethod !== original.method
        || (ipMethod === "manual" && (addressField.text.trim() !== original.address || gatewayField.text.trim() !== original.gateway))
        || (showDnsSettings && dnsField.text.trim() !== original.dns))

    signal loaded(bool autoconnect)

    Layout.fillWidth: true
    spacing: Tokens.spacing.extraSmall / 2
    visible: !!profile

    onProfileChanged: if (initialized) load()
    Component.onCompleted: {
        initialized = true;
        load();
    }

    function load(): void {
        const request = ++generation;
        original = null;
        failed = false;
        saving = false;
        notice = "";
        if (!profile)
            return;
        notice = "Leyendo configuración…";
        Nmcli.getIpv4Config(profile, byUuid, cfg => {
            if (!root || request !== root.generation)
                return;
            root.original = cfg;
            if (!cfg) {
                root.failed = true;
                root.notice = "No se pudo leer un perfil único para esta conexión.";
                return;
            }
            root.loaded(cfg.autoconnect);
            if (!root.editable) {
                root.notice = "Este perfil utiliza una configuración IPv4 avanzada. Edítala en NetworkManager.";
                return;
            }
            root.reset();
        });
    }

    function reset(): void {
        ipMethod = original.method;
        methodSelect.active = ipMethod === "manual" ? manualItem : (ipMethod === "auto-dns" ? autoDnsItem : autoItem);
        addressField.text = original.address;
        gatewayField.text = original.gateway;
        dnsField.text = original.dns;
        for (const field of [addressField, gatewayField, dnsField])
            field.isError = false;
        notice = "";
        failed = false;
    }

    function save(): void {
        if (!enabled || !changed || saving)
            return;
        const fields = ipMethod === "manual" ? [addressField, gatewayField, dnsField] : showDnsSettings ? [dnsField] : [];
        for (const field of fields) {
            if (!field.valid) {
                field.isError = true;
                field.forceActiveFocus();
                return;
            }
        }
        const request = generation;
        const config = {
            uuid: original.uuid,
            method: ipMethod,
            address: ipMethod === "manual" ? addressField.text.trim() : "",
            gateway: ipMethod === "manual" ? gatewayField.text.trim() : "",
            dns: showDnsSettings ? dnsField.text.trim() : ""
        };
        saving = true;
        failed = false;
        notice = "";
        Nmcli.setIpv4Config(config.uuid, config, result => {
            if (!root || request !== root.generation)
                return;
            root.saving = false;
            if (!result?.success) {
                root.failed = true;
                root.notice = "No se pudo guardar la configuración IPv4. Revisa los datos y vuelve a intentarlo.";
                return;
            }
            root.original = config;
            root.reset();
            root.failed = !!result.reapplyFailed;
            root.notice = result.reapplyFailed ? "Perfil guardado. Vuelve a conectar para aplicar los cambios."
                : result.deferred ? "Perfil guardado. Se aplicará en la próxima conexión." : "Configuración IPv4 aplicada.";
        });
    }

    // ---- IPv4 ------------------------------------------------------------
    SectionHeader {
        text: Tr.tr("IPv4")
    }

    SelectRow {
        id: methodSelect
        visible: root.editable
        enabled: !root.saving

        first: true
        last: root.ipMethod === "auto"
        label: width < 470 ? "Modo" : Tr.tr("IP assignment")
        // TRANSLATORS: DHCP and DNS are protocol names, leave them untranslated
        fallbackText: "DHCP"
        fallbackIcon: "lan"

        onSelected: item => root.ipMethod = item === manualItem ? "manual" : (item === autoDnsItem ? "auto-dns" : "auto")

        menuItems: [
            MenuItem {
                id: autoItem

                icon: "lan"
                text: "DHCP"
            },
            MenuItem {
                id: autoDnsItem

                icon: "dns"
                text: "DHCP + DNS manual"
            },
            MenuItem {
                id: manualItem

                icon: "edit"
                text: Tr.trCtx("Manual", "ip configuration method")
            }
        ]

        Behavior on bottomLeftRadius {
            Anim {
                type: Anim.DefaultEffects
            }
        }

        Behavior on bottomRightRadius {
            Anim {
                type: Anim.DefaultEffects
            }
        }
    }

    // Address + gateway: manual only. DNS: manual and DNS-only.
    Item {
        Layout.fillWidth: true
        enabled: root.editable && !root.saving && root.showDnsSettings
        Layout.topMargin: root.showDnsSettings ? Tokens.spacing.large : -parent.spacing
        implicitHeight: root.showDnsSettings ? dnsColumn.implicitHeight : 0
        opacity: root.showDnsSettings ? 1 : 0

        Behavior on Layout.topMargin {
            Anim {
                type: Anim.DefaultEffects
            }
        }

        Behavior on implicitHeight {
            Anim {
                type: Anim.DefaultEffects
            }
        }

        Behavior on opacity {
            Anim {
                type: Anim.DefaultEffects
            }
        }

        ColumnLayout {
            id: dnsColumn

            anchors.left: parent.left
            anchors.right: parent.right
            spacing: root.ipMethod === "manual" ? Tokens.spacing.large : 0

            Behavior on spacing {
                Anim {
                    type: Anim.DefaultEffects
                }
            }

            Item {
                Layout.fillWidth: true
                enabled: root.ipMethod === "manual"
                implicitHeight: root.ipMethod === "manual" ? manualDnsColumn.implicitHeight : 0
                opacity: root.ipMethod === "manual" ? 1 : 0

                Behavior on implicitHeight {
                    Anim {
                        type: Anim.DefaultEffects
                    }
                }

                Behavior on opacity {
                    Anim {
                        type: Anim.DefaultEffects
                    }
                }

                ColumnLayout {
                    id: manualDnsColumn

                    anchors.left: parent.left
                    anchors.right: parent.right
                    spacing: Tokens.spacing.large

                    StyledTextField {
                        id: addressField
                        emptyIsValid: false

                        Layout.fillWidth: true
                        // TRANSLATORS: CIDR is a networking term, leave it untranslated
                        placeholderText: Tr.tr("Address (CIDR)")
                        leadingIcon: "router"
                        supportingText: "Ejemplo · 192.168.1.50/24"
                        errorText: "Usa una dirección con prefijo CIDR"
                        inputMethodHints: Qt.ImhNoPredictiveText
                        validate: /^(?:(?:25[0-5]|2[0-4]\d|1?\d?\d)\.){3}(?:25[0-5]|2[0-4]\d|1?\d?\d)\/(?:3[0-2]|[12]?\d)$/
                    }

                    StyledTextField {
                        id: gatewayField

                        Layout.fillWidth: true
                        placeholderText: Tr.tr("Gateway")
                        leadingIcon: "exit_to_app"
                        errorText: "Usa una dirección IPv4 válida"
                        inputMethodHints: Qt.ImhNoPredictiveText
                        validate: /^$|^(?:(?:25[0-5]|2[0-4]\d|1?\d?\d)\.){3}(?:25[0-5]|2[0-4]\d|1?\d?\d)$/
                    }
                }
            }

            StyledTextField {
                id: dnsField
                emptyIsValid: root.ipMethod !== "auto-dns"

                Layout.fillWidth: true
                placeholderText: Tr.tr("DNS servers")
                leadingIcon: "dns"
                // TRANSLATORS: describes the DNS servers field above: several addresses separated by commas
                supportingText: Tr.tr("Comma-separated")
                errorText: "Indica direcciones IPv4 válidas"
                inputMethodHints: Qt.ImhNoPredictiveText
                validate: /^\s*(?:(?:25[0-5]|2[0-4]\d|1?\d?\d)\.){3}(?:25[0-5]|2[0-4]\d|1?\d?\d)(?:\s*,\s*(?:(?:25[0-5]|2[0-4]\d|1?\d?\d)\.){3}(?:25[0-5]|2[0-4]\d|1?\d?\d))*\s*$/
            }
        }
    }

    StyledText {
        Layout.fillWidth: true
        Layout.topMargin: Tokens.spacing.small
        visible: !!root.notice
        text: root.notice
        wrapMode: Text.Wrap
        color: root.failed ? Colours.palette.m3error : Colours.palette.m3onSurfaceVariant
        font: Tokens.font.body.small
    }

    RowButton {
        first: true
        last: true
        visible: !root.original && root.failed
        icon: "refresh"
        text: "Volver a cargar"
        onClicked: root.load()
    }

    RowLayout {
        Layout.alignment: Qt.AlignRight
        Layout.topMargin: Tokens.spacing.medium
        visible: root.changed || root.saving
        spacing: Tokens.spacing.small

        TextButton {
            type: TextButton.Tonal
            isRound: true
            text: "Deshacer"
            disabled: root.saving
            onClicked: root.reset()
        }
        TextButton {
            isRound: true
            text: root.saving ? "Guardando…" : Tr.tr("Apply")
            disabled: root.saving
            onClicked: root.save()
        }
    }
}
