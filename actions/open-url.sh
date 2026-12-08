#!/bin/bash
# @name Open URL
# @desc Opens a link in the default browser.
# @icon globe
# @title Link
# @param url=https://claude.ai URL to open
[ "$1" = "press" ] && open "$MINIDECK_PARAM_URL"
exit 0
