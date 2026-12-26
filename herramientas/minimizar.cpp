// Hyprland 0.57.2 emits window.minimize for foreign-toplevel requests, but
// discards the equivalent stateRequest from the application's own buttons.
// Forward only that missing event. No input interception or focus policy.
#include <hyprland/src/plugins/PluginAPI.hpp>
#include <hyprland/src/desktop/state/WindowState.hpp>
#include <hyprland/src/desktop/view/window/Window.hpp>
#include <hyprland/src/desktop/view/window/WindowBackend.hpp>

#include <memory>
#include <stdexcept>
#include <string_view>
#include <unordered_map>

namespace {
    static_assert(std::string_view{GIT_COMMIT_HASH} == "11cbc6c577b84ffb1edf4df3fc5b6128c3ae6947",
                  "Review native minimize handling before building for another Hyprland release.");

    struct Bridge {
        std::unordered_map<const Desktop::View::CWindow*, CHyprSignalListener> requests;
        CHyprSignalListener opened, closed;

        void watch(const PHLWINDOW& window) {
            if (!window || !window->mapped())
                return;
            requests[window.get()] = window->backend().m_events.stateRequest.listen(
                [weak = PHLWINDOWREF{window}](const Desktop::View::SBackendStateRequest& state) {
                    // X11 sends normal-state requests on activation. These are
                    // not explicit requests to reveal a minimized application.
                    if (!state.minimized.value_or(false))
                        return;
                    if (const auto w = weak.lock(); w && w->mapped() && !w->isHidden())
                        Event::bus()->m_events.window.minimize.emit(w, true);
                });
        }

        Bridge() {
            auto& events = Event::bus()->m_events.window;
            opened = events.open.listen([this](const PHLWINDOW& w) { watch(w); });
            closed = events.close.listen([this](const PHLWINDOW& w) { requests.erase(w.get()); });
            for (const auto& w : Desktop::windowState()->windows())
                watch(w);
        }
    };
    std::unique_ptr<Bridge> bridge;
}

APICALL EXPORT std::string PLUGIN_API_VERSION() {
    return HYPRLAND_API_VERSION;
}

APICALL EXPORT PLUGIN_DESCRIPTION_INFO PLUGIN_INIT(HANDLE) {
    if (std::string_view{__hyprland_api_get_hash()} != __hyprland_api_get_client_hash())
        throw std::runtime_error("Aetheris: la versión de Hyprland o sus bibliotecas no coincide");
    bridge = std::make_unique<Bridge>();
    return {"aetheris-minimizar", "Peticiones nativas de minimizar", "Aetheris", "1.0"};
}

APICALL EXPORT void PLUGIN_EXIT() {
    bridge.reset();
}
