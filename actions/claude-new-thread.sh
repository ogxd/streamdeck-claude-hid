#!/bin/bash
# @name New Claude thread
# @desc Opens a new Claude Code thread in the Claude desktop app, in a folder, optionally with a prompt.
# @icon claude
# @title New
# @accent #d97757
# @interval once
# @param folder=~/src Project folder (absolute path or ~/...)
# @param prompt Prompt to prefill (optional)
# Uses the Claude app deep link claude://code/new?folder=...&q=...

folder="${MINIDECK_PARAM_FOLDER/#\~/$HOME}"
folder="${folder%/}"

case "$1" in
  render)
    name="$(basename "${folder:-new}")"
    printf '{"bgIcon":"claude","value":"+","footer":"%s"}\n' "${name//\"/}"
    ;;
  press)
    url="claude://code/new"
    query=""
    if [ -n "$folder" ]; then
      query="folder=$(python3 -c 'import sys,urllib.parse;print(urllib.parse.quote(sys.argv[1],safe=""))' "$folder")"
    fi
    if [ -n "$MINIDECK_PARAM_PROMPT" ]; then
      q="$(python3 -c 'import sys,urllib.parse;print(urllib.parse.quote(sys.argv[1],safe=""))' "$MINIDECK_PARAM_PROMPT")"
      query="${query:+$query&}q=$q"
    fi
    open -b com.anthropic.claudefordesktop "$url${query:+?$query}"
    ;;
esac
