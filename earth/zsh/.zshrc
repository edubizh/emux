# emux earth — the SEARCHER: your own zsh, plus earth's commands and prompt.
#
# Your ~/.zshrc loads first, so it is your normal terminal; then earth adds
# its commands (scan · who · ports · air · help) and an amber prompt.
#
# macOS's /etc/zshrc already pointed HISTFILE at this folder (ZDOTDIR) before
# we got here: point it back at your own history first, so nothing you type in
# the searcher is ever written inside the plugin.
HISTFILE=${EARTH_USER_ZDOTDIR:-$HOME}/.zsh_history
if [[ -r "${EARTH_USER_ZDOTDIR:-$HOME}/.zshrc" ]]; then
	ZDOTDIR=${EARTH_USER_ZDOTDIR:-$HOME}
	source "$ZDOTDIR/.zshrc"
else
	ZDOTDIR=${EARTH_USER_ZDOTDIR:-$HOME}
fi
path=("$EARTH_HOME/cmd" $path)
PROMPT='%F{214}earth%f %F{136}▸%f '
RPROMPT=''
"$EARTH_HOME/cmd/help"
