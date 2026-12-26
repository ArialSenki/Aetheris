import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.components.controls
import qs.services
import qs.utils

Item {
    id: root

    property bool hourly: false
    readonly property bool byHour: hourly && Weather.hourlyForecast.length > 0
    Timer { id: cooldown; interval: 30000 }
    implicitWidth: layout.implicitWidth > 800 ? layout.implicitWidth : 840
    implicitHeight: layout.implicitHeight

    ColumnLayout {
        id: layout

        anchors.fill: parent
        spacing: Tokens.spacing.medium

        RowLayout {
            Layout.leftMargin: Tokens.padding.large
            Layout.rightMargin: Tokens.padding.large
            Layout.fillWidth: true

            Column {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                spacing: Tokens.spacing.extraSmall

                StyledText {
                    width: parent.width
                    elide: Text.ElideRight
                    text: Weather.city || (Weather.ipApiRequestPending ? Tr.tr("Loading...") : "Ubicación no disponible")
                    font: Tokens.font.body.builders.large.size(28).weight(Font.DemiBold).build()
                    color: Colours.palette.m3onSurface
                }

                StyledText {
                    text: Tr.formatDateTime(new Date(), "dddd, d MMMM")
                    font: Tokens.font.body.small
                    color: Colours.palette.m3onSurfaceVariant
                }
            }

            Row {
                spacing: Tokens.spacing.largeIncreased

                WeatherStat {
                    icon: "wb_twilight"
                    label: Tr.tr("Sunrise")
                    value: Weather.sunrise
                    colour: Colours.palette.m3tertiary
                }

                WeatherStat {
                    icon: "bedtime"
                    label: Tr.tr("Sunset")
                    value: Weather.sunset
                    colour: Colours.palette.m3tertiary
                }
            }
        }

        StyledRect {
            Layout.fillWidth: true
            implicitHeight: bigInfoRow.implicitHeight + Tokens.padding.small

            radius: Tokens.rounding.extraLarge * 2
            color: Colours.tPalette.m3surfaceContainer

            RowLayout {
                id: bigInfoRow

                anchors.centerIn: parent
                spacing: Tokens.spacing.largeIncreased

                MaterialIcon {
                    Layout.alignment: Qt.AlignVCenter
                    text: Weather.icon
                    fontStyle: Tokens.font.icon.builders.extraLarge.scale(3).build()
                    color: Colours.palette.m3secondary
                    animate: true
                }

                ColumnLayout {
                    Layout.alignment: Qt.AlignVCenter
                    spacing: -Tokens.spacing.small

                    StyledText {
                        text: Weather.temp
                        font: Tokens.font.body.builders.large.size(28 * 2).weight(Font.Medium).build()
                        color: Colours.palette.m3primary
                    }

                    StyledText {
                        Layout.leftMargin: Tokens.padding.extraSmall
                        text: Weather.description
                        font: Tokens.font.body.medium
                        color: Colours.palette.m3onSurfaceVariant
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.medium

            DetailCard {
                icon: "water_drop"
                label: Tr.tr("Humidity")
                value: Weather.cc ? Strings.percent(Weather.humidity) : "—"
                colour: Colours.palette.m3secondary
            }
            DetailCard {
                icon: "thermostat"
                label: Tr.trCtx("Feels like", "apparent temperature")
                value: Weather.feelsLike
                colour: Colours.palette.m3primary
            }
            DetailCard {
                icon: "air"
                label: Tr.tr("Wind")
                value: Weather.cc ? Tr.tr("%1 km/h").arg(Weather.windSpeed) : "—"
                colour: Colours.palette.m3tertiary
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: Tokens.padding.medium
            StyledText {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: root.byHour ? "Próximas horas · hora local de la ciudad" : Tr.tr("7-day forecast")
                font: Tokens.font.body.builders.medium.weight(Font.DemiBold).build()
                color: Colours.palette.m3onSurface
            }
            StyledText {
                visible: !!Weather.cc && !!Weather.lastUpdate
                text: "Actualizado " + Qt.formatTime(new Date(Weather.lastUpdate), "hh:mm")
                font: Tokens.font.label.medium
                color: Colours.palette.m3onSurfaceVariant
            }
            IconTextButton {
                visible: Weather.hourlyForecast.length > 0 && Weather.forecast.length > 0
                text: root.byHour ? "Por días" : "Por horas"
                icon: root.byHour ? "calendar_month" : "schedule"
                type: IconTextButton.Tonal
                Accessible.name: text
                activeFocusOnTab: true
                Keys.onReturnPressed: event => { if (!event.isAutoRepeat) clicked(); }
                onClicked: root.hourly = !root.hourly
            }
            IconButton {
                type: IconButton.Tonal
                icon: "refresh"
                enabled: !cooldown.running && !!Weather.loc
                activeFocusOnTab: true
                Accessible.name: "Actualizar previsión"
                Keys.onReturnPressed: event => { if (!event.isAutoRepeat) clicked(); }
                onClicked: {
                    if (!enabled) return;
                    cooldown.restart();
                    Weather.fetchWeatherData();
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.medium

            Repeater {
                id: forecastRepeater

                model: root.byHour ? Weather.hourlyForecast.slice(0, 7) : Weather.forecast

                StyledRect {
                    id: forecastItem

                    required property int index
                    required property var modelData
                    readonly property date localDate: {
                        if (!modelData.date) return new Date();
                        const [year, month, day] = modelData.date.split(/[\/-]/).map(Number);
                        return new Date(year, month - 1, day, 12);
                    }

                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    opacity: 0
                    Component.onCompleted: entrance.start()
                    NumberAnimation {
                        id: entrance
                        target: forecastItem; property: "opacity"; to: 1
                        duration: Motion.ms(125); easing.type: Easing.OutCubic
                    }
                    implicitHeight: forecastItemColumn.implicitHeight + Tokens.padding.medium * 2

                    radius: Tokens.rounding.large
                    color: index === 0 ? Qt.alpha(Colours.palette.m3primary, 0.12) : Colours.tPalette.m3surfaceContainer
                    border.color: Colours.palette.m3primary
                    border.width: index === 0 ? 1 : 0

                    ColumnLayout {
                        id: forecastItemColumn

                        anchors.centerIn: parent
                        spacing: Tokens.spacing.small

                        StyledText {
                            Layout.alignment: Qt.AlignHCenter
                            text: forecastItem.modelData.timestamp ? forecastItem.modelData.timestamp.slice(11,16) : forecastItem.index === 0 ? Tr.trCtx("Today", "forecast column") : Tr.formatDateTime(forecastItem.localDate, "ddd")
                            font: Tokens.font.body.builders.medium.weight(Font.DemiBold).build()
                            color: Colours.palette.m3primary
                        }

                        StyledText {
                            Layout.topMargin: -Tokens.spacing.extraSmall
                            Layout.alignment: Qt.AlignHCenter
                            text: forecastItem.modelData.timestamp ?
                                (Number.isFinite(forecastItem.modelData.precipChance) ? forecastItem.modelData.precipChance + " % lluvia" : "—")
                                : Tr.formatDateTime(forecastItem.localDate, "d MMM")
                            font: Tokens.font.body.small
                            opacity: 0.7
                            color: Colours.palette.m3onSurfaceVariant
                        }

                        MaterialIcon {
                            Layout.alignment: Qt.AlignHCenter
                            text: forecastItem.modelData.icon
                            fontStyle: Tokens.font.icon.extraLarge
                            color: Colours.palette.m3secondary
                        }

                        StyledText {
                            Layout.alignment: Qt.AlignHCenter
                            text: {
                                if (forecastItem.modelData.timestamp) return Weather.formatTemp(forecastItem.modelData.tempC, true);
                                const min = Weather.formatTemp(forecastItem.modelData.minTempC, true);
                                const max = Weather.formatTemp(forecastItem.modelData.maxTempC, true);
                                return Tr.trCtx("%1 / %2", "min/max temperature").arg(min).arg(max);
                            }
                            font: Tokens.font.body.builders.small.weight(Font.DemiBold).build()
                            color: Colours.palette.m3tertiary
                        }
                    }
                }
            }
        }
    }

    component DetailCard: StyledRect {
        id: detailRoot

        property string icon
        property string label
        property string value
        property color colour

        Layout.fillWidth: true
        Layout.preferredHeight: 60
        radius: Tokens.rounding.medium
        color: Colours.tPalette.m3surfaceContainer

        Row {
            anchors.centerIn: parent
            spacing: Tokens.spacing.medium

            MaterialIcon {
                text: detailRoot.icon
                color: detailRoot.colour
                fontStyle: Tokens.font.icon.large
                anchors.verticalCenter: parent.verticalCenter
            }

            Column {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 0

                StyledText {
                    text: detailRoot.label
                    font: Tokens.font.body.small
                    opacity: 0.7
                    horizontalAlignment: Text.AlignLeft
                }
                StyledText {
                    text: detailRoot.value
                    font: Tokens.font.body.builders.small.weight(Font.DemiBold).build()
                    horizontalAlignment: Text.AlignLeft
                }
            }
        }
    }

    component WeatherStat: Row {
        id: weatherStat

        property string icon
        property string label
        property string value
        property color colour

        spacing: Tokens.spacing.small

        MaterialIcon {
            text: weatherStat.icon
            fontStyle: Tokens.font.icon.extraLarge
            color: weatherStat.colour
        }

        Column {
            StyledText {
                text: weatherStat.label
                font: Tokens.font.body.small
                color: Colours.palette.m3onSurfaceVariant
            }
            StyledText {
                text: weatherStat.value
                font: Tokens.font.body.builders.small.weight(Font.DemiBold).build()
                color: Colours.palette.m3onSurface
            }
        }
    }
}
