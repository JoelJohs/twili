pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
    id: theme

    readonly property string colorsPath: {
        const xdg = Quickshell.env("XDG_CONFIG_HOME");
        if (xdg && xdg.length > 0) return xdg + "/quickshell/theme/colors.json";
        const home = Quickshell.env("HOME");
        if (home && home.length > 0) return home + "/.config/quickshell/theme/colors.json";
        return Quickshell.shellDir + "/theme/colors.json";
    }

    property string mode: "dark"
    property string primary: "#d7bafb"
    property string on_primary: "#3c255a"
    property string primary_container: "#543b72"
    property string on_primary_container: "#f0ddff"
    property string secondary: "#cfc2da"
    property string surface: "#151218"
    property string on_surface: "#e7e0e8"
    property string surface_variant: "#4a454e"
    property string on_surface_variant: "#ccc4cf"
    property string surface_container: "#211e24"
    property string surface_container_high: "#2c292f"
    property string outline: "#958e99"
    property string outline_variant: "#4a454e"
    property string background: "#151218"
    property string on_background: "#e7e0e8"
    property string error: "#ffb4ab"
    property string on_error: "#690005"

    property var _fileView: FileView {
        path: theme.colorsPath
        watchChanges: true
        preload: true

        function reloadColors() {
            try {
                const raw = text();
                if (!raw || raw.trim().length === 0) return;
                const parsed = JSON.parse(raw);
                if (!parsed) return;
                const c = (parsed.colors && typeof parsed.colors === "object") ? parsed.colors : parsed;

                if (parsed.mode) theme.mode = parsed.mode;
                if (c.primary) theme.primary = c.primary;
                if (c.on_primary) theme.on_primary = c.on_primary;
                if (c.primary_container) theme.primary_container = c.primary_container;
                if (c.on_primary_container) theme.on_primary_container = c.on_primary_container;
                if (c.secondary) theme.secondary = c.secondary;
                if (c.surface) theme.surface = c.surface;
                if (c.on_surface) theme.on_surface = c.on_surface;
                if (c.surface_variant) theme.surface_variant = c.surface_variant;
                if (c.on_surface_variant) theme.on_surface_variant = c.on_surface_variant;
                if (c.surface_container) theme.surface_container = c.surface_container;
                if (c.surface_container_high) theme.surface_container_high = c.surface_container_high;
                if (c.outline) theme.outline = c.outline;
                if (c.outline_variant) theme.outline_variant = c.outline_variant;
                if (c.background) theme.background = c.background;
                if (c.on_background) theme.on_background = c.on_background;
                if (c.error) theme.error = c.error;
                if (c.on_error) theme.on_error = c.on_error;
            } catch (err) {
                console.warn("[Theme] Warning parsing colors.json:", err);
            }
        }

        onFileChanged: {
            reload();
            reloadColors();
        }
        onLoaded: reloadColors()
    }

    Component.onCompleted: _fileView.reloadColors()
}
