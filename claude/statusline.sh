#!/usr/bin/env bash
# Claude Code statusLine
# Replicates the look of ~/.config/oh-my-posh/config.yaml (Tokyo Night palette)
# and appends Claude Code session info (model, effort, context usage).

set -u

input=$(cat)

# ---- Tokyo Night palette (truecolor ANSI) ----
RESET=$'\033[0m'
BLUE=$'\033[38;2;122;162;247m'      # terminal-blue    - path
RED=$'\033[38;2;219;75;75m'         # red              - git: dirty
ORANGE=$'\033[38;2;255;158;100m'    # orange           - git: ahead+behind
MAGENTA=$'\033[38;2;187;154;247m'   # terminal-magenta - git: ahead
CYAN=$'\033[38;2;125;207;255m'      # terminal-cyan    - git: behind
WHITE=$'\033[38;2;192;202;245m'     # terminal-white   - git: clean
BLUEBELL=$'\033[38;2;154;165;206m'  # blue-bell        - workspace/worktree
PURPLE=$'\033[38;2;157;124;216m'    # purple           - model name
TEAL=$'\033[38;2;26;188;156m'       # teal             - effort level
GREEN=$'\033[38;2;158;206;106m'     # green            - context ok
YELLOW=$'\033[38;2;224;175;104m'    # terminal-yellow  - context warn

# ---- oh-my-posh git segment icons (Nerd Font) ----
ICON_BRANCH=$''
ICON_IDENTICAL=$'≡'
ICON_AHEAD=$'↑'
ICON_BEHIND=$'↓'
ICON_WORKING=$''
ICON_STAGING=$''

ICON_PATH=$''
ICON_WORKTREE=$''
ICON_MODEL=$''
ICON_EFFORT=$''
ICON_CONTEXT=$''

ICON_RATELIMIT=$''

# ---- Claude Code JSON fields (see statusLine hook schema) ----
cwd=$(printf '%s' "$input" | jq -r '.workspace.project_dir // .workspace.current_dir // .cwd // empty')
model=$(printf '%s' "$input" | jq -r '.model.display_name // empty')
workspace_name=$(printf '%s' "$input" | jq -r '.workspace.git_worktree // .worktree.name // empty')
effort=$(printf '%s' "$input" | jq -r '.effort.level // empty')
used_pct=$(printf '%s' "$input" | jq -r '.context_window.used_percentage // empty')
five_h_pct=$(printf '%s' "$input" | jq -r '.rate_limits.five_hour.used_percentage // empty')
seven_d_pct=$(printf '%s' "$input" | jq -r '.rate_limits.seven_day.used_percentage // empty')
five_h_reset=$(printf '%s' "$input" | jq -r '.rate_limits.five_hour.resets_at // empty')
seven_d_reset=$(printf '%s' "$input" | jq -r '.rate_limits.seven_day.resets_at // empty')

[ -z "$cwd" ] && cwd="$PWD"

# ---- Path segment (abbreviate $HOME to ~, like oh-my-posh "full" style) ----
display_path="${cwd/#$HOME/\~}"

# ---- Git segment ----
git_segment=""
if git --no-optional-locks -C "$cwd" rev-parse --is-inside-work-tree &>/dev/null; then
    status_raw=$(git --no-optional-locks -C "$cwd" status --porcelain=v2 --branch 2>/dev/null)

    branch=$(printf '%s\n' "$status_raw" | awk '/^# branch\.head/ {print $3}')
    if [ "$branch" = "(detached)" ]; then
        branch=$(git --no-optional-locks -C "$cwd" rev-parse --short HEAD 2>/dev/null)
    fi

    # branch.ab only appears when an upstream is configured (mirrors g.Upstream != "").
    has_upstream=0
    ahead=0
    behind=0
    if printf '%s\n' "$status_raw" | grep -q '^# branch\.ab'; then
        has_upstream=1
        ab=$(printf '%s\n' "$status_raw" | awk '/^# branch\.ab/ {print $3, $4}')
        ahead=$(printf '%s' "$ab" | awk '{gsub(/\+/,"",$1); print $1+0}')
        behind=$(printf '%s' "$ab" | awk '{gsub(/-/,"",$2); print $2+0}')
    fi

    # Per-type counts, mirroring oh-my-posh's GitStatus.add(): X = staging (index)
    # column, Y = working (worktree) column of each "1"/"2"/"u" porcelain=v2 line;
    # "?" lines are untracked and only ever counted in Working.
    w_untracked=0; w_added=0; w_modified=0; w_deleted=0; w_unmerged=0
    s_added=0; s_modified=0; s_deleted=0; s_unmerged=0

    while IFS= read -r gline; do
        [ -z "$gline" ] && continue
        case "$gline" in
            \#*) continue ;;
            \?*) w_untracked=$((w_untracked + 1)); continue ;;
        esac
        set -- $gline
        xy="$2"
        x="${xy:0:1}"
        y="${xy:1:1}"
        case "$x" in
            D) s_deleted=$((s_deleted + 1)) ;;
            A) s_added=$((s_added + 1)) ;;
            U) s_unmerged=$((s_unmerged + 1)) ;;
            M|R|C|m) s_modified=$((s_modified + 1)) ;;
        esac
        case "$y" in
            D) w_deleted=$((w_deleted + 1)) ;;
            A) w_added=$((w_added + 1)) ;;
            U) w_unmerged=$((w_unmerged + 1)) ;;
            M|R|C|m) w_modified=$((w_modified + 1)) ;;
        esac
    done <<< "$status_raw"

    working=$((w_untracked + w_added + w_modified + w_deleted + w_unmerged))
    staged=$((s_added + s_modified + s_deleted + s_unmerged))
    changed=$((working + staged))

    if [ "$changed" -gt 0 ]; then
        gcolor="$RED"
    elif [ "$ahead" -gt 0 ] && [ "$behind" -gt 0 ]; then
        gcolor="$ORANGE"
    elif [ "$ahead" -gt 0 ]; then
        gcolor="$MAGENTA"
    elif [ "$behind" -gt 0 ]; then
        gcolor="$CYAN"
    else
        gcolor="$WHITE"
    fi

    # Mirrors setBranchStatus(): ahead+behind > ahead > behind > identical (if
    # tracking an upstream) > nothing.
    ab_str=""
    if [ "$ahead" -gt 0 ] && [ "$behind" -gt 0 ]; then
        ab_str=" ${ICON_AHEAD}${ahead} ${ICON_BEHIND}${behind}"
    elif [ "$ahead" -gt 0 ]; then
        ab_str=" ${ICON_AHEAD}${ahead}"
    elif [ "$behind" -gt 0 ]; then
        ab_str=" ${ICON_BEHIND}${behind}"
    elif [ "$has_upstream" -eq 1 ]; then
        ab_str=" ${ICON_IDENTICAL}"
    fi

    # Mirrors ScmStatus.String(): fixed symbol order, " %s%d" per nonzero counter.
    scm_string() {
        local u=$1 a=$2 m=$3 d=$4 x=$5
        local out=""
        [ "$u" -gt 0 ] && out="${out} ?${u}"
        [ "$a" -gt 0 ] && out="${out} +${a}"
        [ "$m" -gt 0 ] && out="${out} ~${m}"
        [ "$d" -gt 0 ] && out="${out} -${d}"
        [ "$x" -gt 0 ] && out="${out} x${x}"
        printf '%s' "${out# }"
    }

    working_str=$(scm_string "$w_untracked" "$w_added" "$w_modified" "$w_deleted" "$w_unmerged")
    staging_str=$(scm_string 0 "$s_added" "$s_modified" "$s_deleted" "$s_unmerged")

    status_str=""
    [ "$working" -gt 0 ] && status_str="${status_str} ${ICON_WORKING} ${working_str}"
    [ "$working" -gt 0 ] && [ "$staged" -gt 0 ] && status_str="${status_str} |"
    [ "$staged" -gt 0 ] && status_str="${status_str} ${ICON_STAGING} ${staging_str}"

    if [ -n "$branch" ]; then
        git_segment="${gcolor} ${ICON_BRANCH} ${branch}${ab_str}${status_str}${RESET}"
    fi
fi

# ---- Workspace segment (git worktree name, only if inside one) ----
workspace_segment=""
if [ -n "$workspace_name" ] && [ "$workspace_name" != "null" ]; then
    workspace_segment="${BLUEBELL} ${ICON_WORKTREE} ${workspace_name}${RESET}"
fi

# ---- Claude Code segment (model / effort / context) ----
cc_segment=""

if [ -n "$model" ] && [ "$model" != "null" ]; then
    cc_segment="${cc_segment}${PURPLE} ${ICON_MODEL} ${model}${RESET}"
fi

if [ -n "$effort" ] && [ "$effort" != "null" ]; then
    cc_segment="${cc_segment}${TEAL} ${ICON_EFFORT} ${effort}${RESET}"
fi

if [ -n "$used_pct" ] && [ "$used_pct" != "null" ]; then
    pct_int=${used_pct%.*}
    if [ "$pct_int" -ge 80 ] 2>/dev/null; then
        pct_color="$RED"
    elif [ "$pct_int" -ge 50 ] 2>/dev/null; then
        pct_color="$YELLOW"
    else
        pct_color="$GREEN"
    fi
    cc_segment="${cc_segment}${pct_color} ${ICON_CONTEXT} ${pct_int}%${RESET}"
fi

rl_color() {
    local p=$1
    if [ "$p" -ge 80 ] 2>/dev/null; then
        printf '%s' "$RED"
    elif [ "$p" -ge 50 ] 2>/dev/null; then
        printf '%s' "$YELLOW"
    else
        printf '%s' "$GREEN"
    fi
}

# Formats seconds-until-reset as "DdHh" once it spans a day, else "HhMm".
fmt_remaining() {
    local secs=$1
    [ "$secs" -lt 0 ] && secs=0
    local d=$((secs / 86400))
    local h=$(((secs % 86400) / 3600))
    local m=$(((secs % 3600) / 60))
    if [ "$d" -gt 0 ]; then
        printf '%dd%dh' "$d" "$h"
    else
        printf '%dh%dm' "$h" "$m"
    fi
}

now_epoch=$(date +%s)

rl_str=""
if [ -n "$five_h_pct" ] && [ "$five_h_pct" != "null" ]; then
    fh_int=${five_h_pct%.*}
    fh_color=$(rl_color "$fh_int")
    fh_remaining=""
    if [ -n "$five_h_reset" ] && [ "$five_h_reset" != "null" ]; then
        fh_remaining="($(fmt_remaining $((five_h_reset - now_epoch))))"
    fi
    rl_str="${rl_str} ${fh_color}${fh_int}%${RESET}${fh_remaining}"
fi
if [ -n "$seven_d_pct" ] && [ "$seven_d_pct" != "null" ]; then
    sd_int=${seven_d_pct%.*}
    sd_color=$(rl_color "$sd_int")
    sd_remaining=""
    if [ -n "$seven_d_reset" ] && [ "$seven_d_reset" != "null" ]; then
        sd_remaining="($(fmt_remaining $((seven_d_reset - now_epoch))))"
    fi
    rl_str="${rl_str} ${sd_color}${sd_int}%${RESET}${sd_remaining}"
fi
if [ -n "$rl_str" ]; then
    cc_segment="${cc_segment} ${ICON_RATELIMIT}${rl_str}"
fi

# ---- Assemble: path/git/workspace on the left, Claude Code info right-aligned ----
left="${BLUE}${ICON_PATH} ${display_path}${RESET}"
left="${left}${git_segment}"
left="${left}${workspace_segment}"

# Visible column width: strip ANSI escapes, count remaining characters
# 1-for-1. All icons used here render single-width in this terminal setup.
visible_width() {
    local stripped
    stripped=$(printf '%s' "$1" | sed -E $'s/\x1b\\[[0-9;]*m//g')
    printf '%s' "${#stripped}"
}

left_width=$(visible_width "$left")
right_width=$(visible_width "$cc_segment")

# Leave a right margin: Claude Code's own footer notifications (verbose token
# counter, MCP errors, etc.) share this row and can truncate content pushed to
# the exact terminal edge.
RIGHT_MARGIN=3
cols=$(( ${COLUMNS:-80} - RIGHT_MARGIN ))
pad=$((cols - left_width - right_width))
[ "$pad" -lt 1 ] && pad=1

printf '%s%*s%s\n' "$left" "$pad" "" "$cc_segment"
