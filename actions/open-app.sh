#!/bin/bash
# @name Open app
# @desc Opens or brings forward an application.
# @icon app
# @interval once
# @param app=Safari Application name (as in /Applications)
# @param label Key label (defaults to the app name)
case "$1" in
  press) open -a "$MINIDECK_PARAM_APP" ;;
  render)
    label="${MINIDECK_PARAM_LABEL:-$MINIDECK_PARAM_APP}"
    printf '{"icon":"app","title":"%s"}\n' "${label//\"/}"
    ;;
esac
