import QtQuick
import Caelestia.Config
import qs.services

ColorAnimation {
    duration: Motion.duration(Tokens.anim.durations.expressiveSlowEffects)
    easing: Motion.smooth ? Tokens.anim.standard : Tokens.anim.expressiveSlowEffects
}
