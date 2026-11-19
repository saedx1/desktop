############################################
# █▀▀ █▀█ █▀▄▀█ █▀█ █░░ █▀▀ ▀█▀ █ █▀█ █▄░█ #
# █▄▄ █▄█ █░▀░█ █▀▀ █▄▄ ██▄ ░█░ █ █▄█ █░▀█ #
############################################

setopt autocd

autoload -Uz bashcompinit; bashcompinit
autoload -Uz compinit; compinit
autoload -z edit-command-line


source /usr/share/fzf/key-bindings.zsh
source /usr/share/fzf/completion.zsh

WORDCHARS='~!#$%^&*(){}[]<>?.+;-'

zstyle ':completion:*' completer _complete
zstyle ':completion:*' matcher-list '' 'm:{[:lower:][:upper:]}={[:upper:][:lower:]}' '+l:|=* r:|=*'

zle -N edit-command-line


#############################
# █▀█ █▀█ █▀█ █▀▄▀█ █▀█ ▀█▀ #
# █▀▀ █▀▄ █▄█ █░▀░█ █▀▀ ░█░ #
#############################

autoload -U colors && colors
setopt PROMPT_SUBST
# unsetopt PROMPT_SP

git_prompt_info() {
    local branch=$(git branch --show-current 2>/dev/null)
    [ -n "$branch" ] && echo " %F{8}($branch)%f"
}

PROMPT='%n@%m %1~$(git_prompt_info) %# '

export LC_ALL=en_US.UTF-8


###########################
# ▄▀█ █░░ █ ▄▀█ █▀ █▀▀ █▀ #
# █▀█ █▄▄ █ █▀█ ▄█ ██▄ ▄█ #
###########################

command -v bat >/dev/null && alias cat="bat"
alias ls="ls --color=auto"
alias ll="ls -l"
alias n="nvim"
 
alias gsu='git status'
alias ga='git add -u'
alias gco='git commit'
alias gpu='git push'
alias gpuu='git push -u origin $(git branch --show-current)'
alias gpl='git pull'
alias gd='git diff'

alias gwl='git worktree list'
alias gwa='git worktree add'
alias gwr='git worktree remove --force'
alias gwp='git worktree prune'


###########################
# █░█ █ █▀ ▀█▀ █▀█ █▀█ █▄█#
# █▀█ █ ▄█ ░█░ █▄█ █▀▄ ░█░#
###########################

export HISTSIZE=10000
export SAVEHIST=1000000
export HISTFILESIZE=1000000000
export HISTTIMEFORMAT="[%F %T] "
setopt INC_APPEND_HISTORY
setopt EXTENDED_HISTORY


##############################
# █░█ █▀▀ █░░ █▀█ █▀▀ █▀█ █▀ #
# █▀█ ██▄ █▄▄ █▀▀ ██▄ █▀▄ ▄█ #
##############################


func delete_tag() {
    git tag -d $1
    git push --delete origin $1
}


func write_progress() {
    watch -d grep -e Dirty: -e Writeback: /proc/meminfo
}

find_and_open() {
    filename=$(find $HOME/repos -maxdepth 1 -type d | fzf)
    if [ -n "$filename" ]
    then
        if [ -d "$filename" ]; then
            cd "$filename"
            # Check if we're in a bare repo with worktrees
            if git rev-parse --is-bare-repository >/dev/null 2>&1 && [ "$(git rev-parse --is-bare-repository)" = "true" ]; then
                # Show available worktrees and let user choose
                worktree=$(git worktree list | fzf --header="Select worktree:")
                if [ -n "$worktree" ]; then
                    worktree_path=$(echo "$worktree" | awk '{print $1}')
                    cd "$worktree_path" && nvim .
                fi
            else
                nvim .
            fi
        fi
    fi
}

listening_ports() {
    netstat -tulpn | grep LISTEN
}

clip() {
    cat $1 | xclip -selection clipboard
}

#######################################
# █▀ █░█ █▀▀ █░░ █░░   █▄▀ █▀▀ █▄█ █▀ #
# ▄█ █▀█ ██▄ █▄▄ █▄▄   █░█ ██▄ ░█░ ▄█ #
#######################################

bindkey '^[[1;5D' backward-word
bindkey '^[[1;5C' forward-word
bindkey '^H' backward-kill-word
bindkey '^[[M' kill-word
bindkey "^[[A" history-beginning-search-backward
bindkey "^[[B" history-beginning-search-forward
bindkey "^[[H" beginning-of-line
bindkey "^[[4~" end-of-line
bindkey "^[[P" delete-char-or-list
bindkey "^X^E" edit-command-line
bindkey '^[^?' backward-kill-word
bindkey '^[.' insert-last-word

bindkey -s "^f" 'find_and_open\n'


autoload -Uz add-zsh-hook
_title_precmd() { print -Pn "\e]0;%~\a" }
_title_preexec() { print -Pn "\e]0;%~ — "; print -rn -- "${1[1,80]}"; print -n "\a" }
add-zsh-hook precmd _title_precmd
add-zsh-hook preexec _title_preexec
export NVIM_NOTTYFAST=1  # st does not answer nvim OSC11/DSR bg query (E1568)

[ -f "$ZDOTDIR/local.zsh" ] && . "$ZDOTDIR/local.zsh"
