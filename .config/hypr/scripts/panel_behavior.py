"""Receive outside-click notifications from Hyprland, never dismiss on focus loss."""
import signal
from gi.repository import GLib, Gtk

def install(window, app):
    visual = window.get_screen().get_rgba_visual()
    if visual is not None:
        window.set_visual(visual)
    def clicked_outside():
        # A menu or modal owns its own dismissal; don't discard pairing/password input.
        if Gtk.grab_get_current() is None:
            app.quit()
        return True
    source = GLib.unix_signal_add(GLib.PRIORITY_DEFAULT, signal.SIGUSR1, clicked_outside)
    window.connect('destroy', lambda *_: GLib.source_remove(source))


def consume_dismissed_click(panel_class):
    """Suppress only the bar click that just closed this same panel."""
    import json
    import os
    from pathlib import Path
    import subprocess
    import time
    runtime = os.environ.get('XDG_RUNTIME_DIR')
    if not runtime:
        return False
    marker = Path(runtime) / ('hypr-dismiss-' + panel_class)
    try:
        stamp, x, y = map(float, marker.read_text().split())
        marker.unlink(missing_ok=True)
        if not 0 <= time.clock_gettime(time.CLOCK_BOOTTIME) - stamp < 0.8:
            return False
        cursor = json.loads(subprocess.check_output(['hyprctl', 'cursorpos', '-j'], text=True, timeout=1))
        return abs(cursor['x'] - x) < 4 and abs(cursor['y'] - y) < 4
    except (OSError, ValueError, KeyError, subprocess.SubprocessError):
        return False
