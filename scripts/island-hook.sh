# Islet: when a terminal command runs 10 seconds or more, say on the island that it finished
# (or failed), unless you're looking at its terminal. Source it from ~/.bashrc or ~/.zshrc,
# after Starship or any other prompt setup:
#
#     source <islet folder>/scripts/island-hook.sh
#
# ISLET_ISLAND_AFTER     seconds a command must run first (default 10)
# ISLET_ISLAND_IGNORE    commands that never report: programs you sit in, not wait on
# Off in Settings → Island → "Finished commands".

: "${ISLET_ISLAND_AFTER:=10}"
: "${ISLET_ISLAND_IGNORE:=nvim vim vi nano less more man top htop btop yazi y lazygit ssh claude zellij tmux journal watch tail fzf python python3 node lua mpv sudoedit}"

_islet_island_report() {   # status, seconds, command
    local s=$1 d=$2 cmd=$3 first
    read -r first _ <<< "$cmd"
    [[ -z $first || " $ISLET_ISLAND_IGNORE " == *" ${first##*/} "* ]] && return
    (( s == 130 )) && return          # Ctrl+C: you were there
    local t
    if (( d >= 3600 )); then t="$((d / 3600))h $((d % 3600 / 60))m"
    elif (( d >= 60 )); then t="$((d / 60))m $((d % 60))s"
    else t="${d}s"; fi
    (( ${#cmd} > 40 )) && cmd="${cmd:0:39}…"
    if (( s == 0 )); then
        set -- "$cmd" "Done in $t" --icon check --color green
    else
        set -- "$cmd" "Failed ($s) after $t" --icon diagError --color red
    fi
    ( "$_ISLET_ISLAND" "$@" --key command --away --pid "$_ISLET_SHELL_PID" >/dev/null 2>&1 & )
}

if [[ -n ${BASH_VERSION-} ]]; then
    _ISLET_ISLAND="$(dirname -- "$(realpath -- "${BASH_SOURCE[0]}")")/island"
    _ISLET_SHELL_PID=$$
    # PS0 is expanded as a command starts (not for an empty line): note the time there. The
    # variable must be set (0) for bash to evaluate the offset at all
    _islet_t=0
    if [[ ${PS0-} != *_islet_t* ]]; then
        PS0='${_islet_t:$((_islet_t=EPOCHSECONDS,0)):0}'"${PS0-}"
    fi
    _islet_island_precmd() {
        local s=$?
        if (( _islet_t > 0 )); then
            local d=$((EPOCHSECONDS - _islet_t))
            _islet_t=0
            (( d >= ISLET_ISLAND_AFTER )) && _islet_island_report "$s" "$d" "$(HISTTIMEFORMAT= fc -ln -1 2>/dev/null | sed 's/^[[:space:]]*//')"
        fi
        return $s
    }
    if [[ ${PROMPT_COMMAND-} != *_islet_island_precmd* ]]; then
        PROMPT_COMMAND="${PROMPT_COMMAND:+$PROMPT_COMMAND; }_islet_island_precmd"
    fi
elif [[ -n ${ZSH_VERSION-} ]]; then
    _ISLET_ISLAND="${${(%):-%x}:A:h}/island"
    _ISLET_SHELL_PID=$$
    zmodload zsh/datetime
    autoload -Uz add-zsh-hook
    _islet_island_preexec() { _islet_t=$EPOCHSECONDS; _islet_cmd=$1; }
    _islet_island_precmd() {
        local s=$?
        if [[ -n ${_islet_t-} ]]; then
            local d=$((EPOCHSECONDS - _islet_t))
            _islet_t=
            (( d >= ISLET_ISLAND_AFTER )) && _islet_island_report "$s" "$d" "$_islet_cmd"
        fi
        return $s
    }
    add-zsh-hook preexec _islet_island_preexec
    add-zsh-hook precmd _islet_island_precmd
fi
