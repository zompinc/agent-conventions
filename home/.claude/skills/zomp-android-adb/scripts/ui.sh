#!/bin/sh
# Reads an Android screen over adb and taps elements by their text.
#
#   ui.sh list              every element with text or a description
#   ui.sh tap "Pair"        tap the element whose text or description is exactly this
#   ui.sh wait "name" [30]  wait up to N seconds (default 30) for it to appear
#
# Set ADB_SERIAL to the device, as `adb devices` lists it. Each call dumps the
# screen afresh, so coordinates are never stale.

set -eu

if [ -z "${ADB_SERIAL:-}" ]; then
  echo "set ADB_SERIAL to the device's serial" >&2
  exit 2
fi
# Keep Git Bash from rewriting the device path into a Windows one.
export MSYS_NO_PATHCONV=1

# Prints "text<TAB>description<TAB>x y" for each element with either, x y
# being its centre. One awk pass, since a process per element is slow.
elements() {
  adb -s "$ADB_SERIAL" shell uiautomator dump /sdcard/ui.xml > /dev/null
  adb -s "$ADB_SERIAL" exec-out cat /sdcard/ui.xml | grep -o '<node [^>]*>' | awk '
    function attr(node, name,   i, rest) {
      i = index(node, " " name "=\"")
      if (i == 0) return ""
      rest = substr(node, i + length(name) + 3)
      return substr(rest, 1, index(rest, "\"") - 1)
    }
    function decode(s) {
      gsub(/&quot;/, "\"", s); gsub(/&apos;/, "'\''", s)
      gsub(/&lt;/, "<", s); gsub(/&gt;/, ">", s); gsub(/&#10;/, " ", s)
      gsub(/&amp;/, "\\&", s)
      return s
    }
    {
      text = decode(attr($0, "text")); desc = decode(attr($0, "content-desc"))
      if (text == "" && desc == "") next
      bounds = attr($0, "bounds"); gsub(/[^0-9]+/, " ", bounds)
      if (split(bounds, b, " ") != 4) next
      printf "%s\t%s\t%d %d\n", text, desc, (b[1] + b[3]) / 2, (b[2] + b[4]) / 2
    }'
}

# The centre of the element whose text or description is exactly $1.
find_element() {
  elements | awk -F '\t' -v want="$1" '$1 == want || $2 == want { print $3; exit }'
}

case "${1:-list}" in
  list)
    elements
    ;;
  tap)
    [ $# -ge 2 ] || { sed -n '2,7s/^# \{0,1\}//p' "$0" >&2; exit 2; }
    centre=$(find_element "$2")
    if [ -z "$centre" ]; then
      echo "not on screen: $2" >&2
      exit 1
    fi
    # Word splitting gives input tap its two coordinates.
    # shellcheck disable=SC2086
    adb -s "$ADB_SERIAL" shell input tap $centre
    echo "tapped '$2' at $centre"
    ;;
  wait)
    [ $# -ge 2 ] || { sed -n '2,7s/^# \{0,1\}//p' "$0" >&2; exit 2; }
    left=${3:-30}
    while [ "$left" -gt 0 ]; do
      if [ -n "$(find_element "$2")" ]; then
        echo "found '$2'"
        exit 0
      fi
      sleep 1
      left=$((left - 1))
    done
    echo "did not appear: $2" >&2
    exit 1
    ;;
  *)
    sed -n '2,7s/^# \{0,1\}//p' "$0" >&2
    exit 2
    ;;
esac
