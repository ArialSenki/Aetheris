pragma Singleton

import QtQuick
import qs.services

/**
 * NetworkConnection
 *
 * Centralized utility for network connection logic. Provides a single source of truth
 * for connecting to wireless networks, eliminating code duplication across
 * controlcenter components and bar popouts.
 *
 * Usage:
 * ```qml
 * import qs.utils
 *
 * // With Session object (controlcenter)
 * NetworkConnection.handleConnect(network, session);
 *
 * // Without Session object (bar popouts) - provide password dialog callback
 * NetworkConnection.handleConnect(network, null, (network) => {
 *     // Show password dialog
 *     root.passwordNetwork = network;
 *     root.showPasswordDialog = true;
 * });
 * ```
 */
QtObject {
    id: root

    // NetworkManager switches devices when activation succeeds. Do not
    // disconnect the current network while waiting for credentials.
    function handleConnect(network, session, onPasswordNeeded, onResult): void {
        if (!network)
            return;
        const target = { ssid: network.ssid, bssid: network.bssid, isSecure: network.isSecure };
        if (target.isSecure && !Nmcli.hasSavedProfile(target.ssid)) {
            if (session?.network) {
                session.network.pendingNetwork = target;
                session.network.showPasswordDialog = true;
            } else {
                onPasswordNeeded?.(target);
            }
            return;
        }
        Nmcli.connectToNetwork(target.ssid, "", target.bssid, onResult || null);
    }

    /**
     * Connect to a wireless network with a provided password.
     * Used by password dialogs when the user has already entered a password.
     *
     * @param network The network object to connect to (must have ssid, bssid properties)
     * @param password The password to use for connection
     * @param onResult Optional callback function(result) called with connection result
     */
    function connectWithPassword(network, password, onResult): void {
        if (!network) {
            return;
        }

        Nmcli.connectToNetwork(network.ssid, password || "", network.bssid || "", onResult || null);
    }
}
