#!/bin/bash
# @name Run command
# @desc Runs a shell command. Fails visibly (red border) when it exits non-zero.
# @icon terminal
# @title Run
# @param command Shell command to run
[ "$1" = "press" ] || exit 0
exec /bin/zsh -lc "$MINIDECK_PARAM_COMMAND"
