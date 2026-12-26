"""Activate a new personal Wi-Fi profile from a single private stdin message."""
import json
import os
import pwd
import re
import resource
import signal
import sys
import gi

gi.require_version("NM", "1.0")
from gi.repository import Gio, GLib, NM

SEC = getattr(NM, "80211ApSecurityFlags")
OK, FAILED, SAVED, INVALID, UNSUPPORTED, TEMPORARY = range(6)


def make_profile(ssid, password, hidden, method):
    profile = NM.SimpleConnection.new()
    meta = NM.SettingConnection.new()
    meta.props.id = ssid
    meta.props.uuid = NM.utils_uuid_generate()
    meta.props.type = NM.SETTING_WIRELESS_SETTING_NAME
    meta.props.autoconnect = False
    if not meta.add_permission("user", pwd.getpwuid(os.getuid()).pw_name, None):
        raise ValueError()
    profile.add_setting(meta)
    wifi = NM.SettingWireless.new()
    wifi.props.ssid = GLib.Bytes.new(ssid.encode())
    wifi.props.mode = "infrastructure"
    wifi.props.hidden = hidden
    profile.add_setting(wifi)
    security = NM.SettingWirelessSecurity.new()
    security.props.key_mgmt = method
    security.props.psk = password
    profile.add_setting(security)
    profile.verify()
    return profile


def ssid_bytes(obj):
    val = obj.get_ssid()
    return val.get_data() if val is not None else None


def choose(devices, ssid, bssid, hidden):
    matches = []
    for dev in devices:
        for ap in dev.get_access_points():
            if ssid_bytes(ap) != ssid or (bssid and ap.get_bssid().lower() != bssid.lower()):
                continue
            flags = ap.get_rsn_flags() | ap.get_wpa_flags()
            if flags & SEC.KEY_MGMT_SAE:
                method = "sae"
            elif flags & SEC.KEY_MGMT_PSK:
                method = "wpa-psk"
            else:
                continue
            matches.append((dev, ap, method))
    if matches:
        return max(matches, key=lambda x: x[1].get_strength())
    if hidden and not bssid and devices:
        return devices[0], None, "wpa-psk"
    return None


def activate(client, profile, dev, ap):
    # A rejected key must never replace a saved profile or leave a stale one.
    # A volatile connection disappears when NetworkManager deactivates it.
    loop = GLib.MainLoop()
    cancel = Gio.Cancellable()
    status = FAILED
    saving = False
    active = None

    def finish(code):
        nonlocal status
        status = code
        loop.quit()

    def persisted(remote, result, *_):
        try:
            remote.update2_finish(result)
        except GLib.Error:
            finish(TEMPORARY)
        else:
            finish(OK)

    def state_changed(conn, *_):
        nonlocal saving
        if conn.get_state() in (NM.ActiveConnectionState.DEACTIVATING, NM.ActiveConnectionState.DEACTIVATED):
            finish(FAILED)
        elif conn.get_state() == NM.ActiveConnectionState.ACTIVATED and not saving:
            saving = True
            remote = conn.get_connection()
            if not remote or remote.get_uuid() != profile.get_uuid():
                finish(TEMPORARY)
                return
            try:
                # Preserve the completed IP and radio settings supplied by NM.
                complete = NM.SimpleConnection.new_clone(remote)
                complete.get_setting_connection().props.autoconnect = True
                complete.get_setting_wireless_security().props.psk = profile.get_setting_wireless_security().get_psk()
                complete.verify()
                remote.update2(complete.to_dbus(NM.ConnectionSerializationFlags.ALL),
                               NM.SettingsUpdate2Flags.TO_DISK, None, cancel, persisted, None)
            except Exception:
                finish(TEMPORARY)

    def started(source, result, *_):
        nonlocal active
        try:
            active, _ = source.add_and_activate_connection2_finish(result)
            active.connect("state-changed", state_changed)
            state_changed(active)
        except Exception:
            finish(FAILED)

    def timeout():
        cancel.cancel()
        if active is not None and not saving:
            client.deactivate_connection_async(active, None, None, None)
        finish(TEMPORARY if saving else FAILED)
        return GLib.SOURCE_REMOVE

    opts = GLib.Variant("a{sv}", {"persist": GLib.Variant("s", "volatile")})
    client.add_and_activate_connection2(profile, dev, ap.get_path() if ap else None,
                                        opts, cancel, started, None)
    timer = GLib.timeout_source_new(23000)
    timer.set_callback(lambda *_: timeout())
    timer.attach(None)
    loop.run()
    timer.destroy()
    return status


def connect(data):
    ssid, secret, mac, hidden = data
    if (not all(isinstance(s, str) for s in (ssid, secret, mac)) or type(hidden) is not bool
            or not 1 <= len(ssid.encode()) <= 32 or any(ch in ssid + secret for ch in "\x00\n\r")
            or (mac and not re.fullmatch(r"(?:[\da-fA-F]{2}:){5}[\da-fA-F]{2}", mac))
            or not NM.utils_wpa_psk_valid(secret)):
        return INVALID
    client = NM.Client.new(None)
    for connection in client.get_connections():
        wifi = connection.get_setting_wireless()
        if wifi and ssid_bytes(wifi) == ssid.encode():
            return SAVED
    devices = [d for d in client.get_devices() if isinstance(d, NM.DeviceWifi) and d.get_managed()]
    target = choose(devices, ssid.encode(), mac, hidden)
    if not target:
        return UNSUPPORTED
    dev, ap, method = target
    if method == "sae" and len(secret.encode()) == 64:
        if not (ap.get_rsn_flags() | ap.get_wpa_flags()) & SEC.KEY_MGMT_PSK:
            return INVALID
        method = "wpa-psk"
    return activate(client, make_profile(ssid, secret, hidden, method), dev, ap)


if __name__ == "__main__":
    resource.setrlimit(resource.RLIMIT_CORE, (0, 0))
    signal.alarm(26)
    try:
        code = connect(json.loads(sys.stdin.buffer.readline(2048)))
    except Exception:
        code = FAILED
    sys.exit(code)
