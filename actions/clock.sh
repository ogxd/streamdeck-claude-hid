#!/bin/bash
# @name Clock
# @desc Current time and date. Example of a key that refreshes itself.
# @icon calendar
# @interval 15
case "$1" in
  render) printf '{"value":"%s","footer":"%s"}\n' "$(date +%H:%M)" "$(date '+%a %d')" ;;
  press) open -a Calendar ;;
esac
