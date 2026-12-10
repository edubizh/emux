# shellcheck shell=bash
# emux earth — the SEARCHER for bash users: your own ~/.bashrc, plus earth's
# commands (scan · who · ports · air · help) and an amber prompt.
# shellcheck disable=SC1091
[ -r "$HOME/.bashrc" ] && . "$HOME/.bashrc"
PATH="$EARTH_HOME/cmd:$PATH"
PS1='\[\e[38;5;214m\]earth\[\e[0m\] \[\e[38;5;136m\]▸\[\e[0m\] '
"$EARTH_HOME/cmd/help"
