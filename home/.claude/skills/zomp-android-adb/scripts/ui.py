"""Read an Android screen over adb and tap elements by their text.

Set ADB_SERIAL to the device (as `adb devices` lists it).

    python -I ui.py list              every element with text or a description
    python -I ui.py tap "Pair"        tap the element whose text or description is exactly this
    python -I ui.py wait "name" [30]  wait up to N seconds (default 30) for it to appear

Each call dumps the screen afresh, so coordinates are never stale.
"""

import os
import re
import subprocess
import sys
import tempfile
import time

SERIAL = os.environ.get("ADB_SERIAL")
# Keep Git Bash from rewriting the device path into a Windows one.
ENV = dict(os.environ, MSYS_NO_PATHCONV="1")
DEVICE_DUMP = "/sdcard/ui.xml"


def adb(*args):
    serial = ["-s", SERIAL] if SERIAL else []
    return subprocess.run(["adb", *serial, *args], capture_output=True, text=True, env=ENV).stdout


def elements():
    """(text, content-desc, (x, y) centre) for each element with either."""
    adb("shell", "uiautomator", "dump", DEVICE_DUMP)
    local = os.path.join(tempfile.gettempdir(), "adb-ui.xml")
    adb("pull", DEVICE_DUMP, local)
    with open(local, encoding="utf-8") as f:
        xml = f.read()
    for node in re.findall(r"<node [^>]*>", xml):
        attrs = dict(re.findall(r'([\w-]+)="([^"]*)"', node))
        text, desc = attrs.get("text", ""), attrs.get("content-desc", "")
        bounds = [int(n) for n in re.findall(r"\d+", attrs.get("bounds", ""))]
        if (text or desc) and len(bounds) == 4:
            x0, y0, x1, y1 = bounds
            yield text, desc, ((x0 + x1) // 2, (y0 + y1) // 2)


def find(want):
    for text, desc, centre in elements():
        if want in (text, desc):
            return centre
    return None


def main():
    if not SERIAL:
        sys.exit("set ADB_SERIAL to the device's serial")
    cmd = sys.argv[1] if len(sys.argv) > 1 else "list"
    if cmd == "list":
        for text, desc, centre in elements():
            print(repr(text), repr(desc), centre)
    elif cmd == "tap" and len(sys.argv) > 2:
        centre = find(sys.argv[2])
        if centre is None:
            sys.exit(f"not on screen: {sys.argv[2]!r}")
        adb("shell", "input", "tap", str(centre[0]), str(centre[1]))
        print(f"tapped {sys.argv[2]!r} at {centre[0]},{centre[1]}")
    elif cmd == "wait" and len(sys.argv) > 2:
        deadline = time.monotonic() + (float(sys.argv[3]) if len(sys.argv) > 3 else 30)
        while time.monotonic() < deadline:
            if find(sys.argv[2]) is not None:
                print(f"found {sys.argv[2]!r}")
                return
            time.sleep(1)
        sys.exit(f"did not appear: {sys.argv[2]!r}")
    else:
        sys.exit(__doc__)


main()
