#!/bin/bash
# @name Hotkey
# @desc Sends a keyboard shortcut, like ctrl+cmd+q. Needs Accessibility for mini-hid.
# @icon bolt
# @title Hotkey
# @param combo=ctrl+cmd+q Shortcut: modifiers (cmd, ctrl, alt, shift) and a key, joined by +
[ "$1" = "press" ] || exit 0

IFS='+' read -ra parts <<< "$(echo "$MINIDECK_PARAM_COMBO" | tr '[:upper:]' '[:lower:]' | tr -d ' ')"
mods=()
key=""
for p in "${parts[@]}"; do
  case "$p" in
    cmd|command) mods+=("command down") ;;
    ctrl|control) mods+=("control down") ;;
    alt|opt|option) mods+=("option down") ;;
    shift) mods+=("shift down") ;;
    *) key="$p" ;;
  esac
done

# Named keys use key codes, anything else is typed as a character.
case "$key" in
  return|enter) stroke="key code 36" ;;
  tab) stroke="key code 48" ;;
  space) stroke="key code 49" ;;
  delete|backspace) stroke="key code 51" ;;
  esc|escape) stroke="key code 53" ;;
  left) stroke="key code 123" ;;
  right) stroke="key code 124" ;;
  down) stroke="key code 125" ;;
  up) stroke="key code 126" ;;
  f1) stroke="key code 122" ;; f2) stroke="key code 120" ;; f3) stroke="key code 99" ;;
  f4) stroke="key code 118" ;; f5) stroke="key code 96" ;; f6) stroke="key code 97" ;;
  *) stroke="keystroke \"$key\"" ;;
esac

using=""
if [ ${#mods[@]} -gt 0 ]; then
  using=" using {$(IFS=,; echo "${mods[*]}" | sed 's/,/, /g')}"
fi
osascript -e "tell application \"System Events\" to $stroke$using"
