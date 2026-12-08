#!/bin/bash
# @name Claude push to talk
# @desc Hold to dictate into the open Claude desktop thread, release to stop. Uses the Claude app's dictation shortcut.
# @icon mic
# @title Talk
# @accent #d97757
# @updown
# @param shortcut=cmd+d Claude app dictation shortcut (Settings in the Claude app)
# @param send:bool=false Send the message after releasing
# @param send_delay=1.5 Seconds to wait for the transcript before sending
# Needs Accessibility for mini-hid (keystrokes) the first time.

send_combo() {
  local combo mods=() key="" using=""
  combo="$(echo "$1" | tr '[:upper:]' '[:lower:]' | tr -d ' ')"
  IFS='+' read -ra parts <<< "$combo"
  for p in "${parts[@]}"; do
    case "$p" in
      cmd|command) mods+=("command down") ;;
      ctrl|control) mods+=("control down") ;;
      alt|opt|option) mods+=("option down") ;;
      shift) mods+=("shift down") ;;
      *) key="$p" ;;
    esac
  done
  [ ${#mods[@]} -gt 0 ] && using=" using {$(IFS=,; echo "${mods[*]}" | sed 's/,/, /g')}"
  osascript \
    -e 'tell application id "com.anthropic.claudefordesktop" to activate' \
    -e 'delay 0.15' \
    -e "tell application \"System Events\" to keystroke \"$key\"$using"
}

case "$1" in
  down)
    send_combo "$MINIDECK_PARAM_SHORTCUT" || exit 1
    echo '{"icon":"mic","title":"Listening","color":"#5a1414","accent":"#ff6b6b"}'
    ;;
  up)
    send_combo "$MINIDECK_PARAM_SHORTCUT" || exit 1
    if [ "$MINIDECK_PARAM_SEND" = "true" ]; then
      sleep "${MINIDECK_PARAM_SEND_DELAY:-1.5}"
      osascript \
        -e 'tell application id "com.anthropic.claudefordesktop" to activate' \
        -e 'tell application "System Events" to key code 36'
    fi
    echo '{"icon":"mic","title":"Talk","accent":"#d97757"}'
    ;;
esac
