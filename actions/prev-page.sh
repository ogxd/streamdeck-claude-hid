#!/bin/bash
# @name Previous page
# @desc Switches the deck to the previous page (wraps around).
# @icon prev
# @title Back
[ "$1" = "press" ] && echo '{"goto":"prev"}'
exit 0
