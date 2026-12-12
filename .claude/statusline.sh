#!/bin/zsh
#
# Claude Code のステータスライン。stdin にセッション情報の JSON が渡される。
# 仕様: https://code.claude.com/docs/en/statusline
#
# 色は .tmux.conf のパレットに揃える。
#   青 = 情報 / 緑 = 余裕 / 黄 = 注意 / 赤 = 危険
#
# NOTE: イベントごと (300ms デバウンス) に実行されるので、git のような遅いコマンドは呼ばない。
#       カレントディレクトリと git の状態は tmux のフッター側が表示するため、
#       ここでは Claude Code しか知らない情報 (モデル・コンテキスト・変更行数) に絞る。

emulate -L zsh

local BLUE=$'\033[38;2;106;144;205m'
local GREEN=$'\033[38;2;52;168;83m'
local YELLOW=$'\033[38;2;251;188;4m'
local RED=$'\033[38;2;234;67;53m'
local NORMAL=$'\033[38;2;154;158;171m'
local RESET=$'\033[0m'

# jq は 1 回だけ呼び、1 行 1 値で受け取る
local -a fields
fields=("${(@f)$(jq -r '[
  (.model.display_name // "?"),
  (if .workspace.repo.name then "\(.workspace.repo.owner)/\(.workspace.repo.name)"
   else (((.workspace.project_dir // .cwd // "") | split("/") | last) // "") end),
  (.workspace.git_worktree // ""),
  (.effort.level // ""),
  (if .fast_mode == true then "fast" else "" end),
  (if .thinking.enabled == false then "think:off" else "" end),
  (.rate_limits.five_hour.used_percentage | if . then floor else "" end),
  (.rate_limits.five_hour.resets_at | if . then (floor | strflocaltime("%H:%M")) else "" end),
  (.rate_limits.seven_day.used_percentage | if . then floor else "" end),
  (.rate_limits.seven_day.resets_at | if . then (floor | strflocaltime("%m/%d %H:%M")) else "" end),
  (.pr.number // ""),
  (.pr.review_state // ""),
  (.pr.url // ""),
  ((.context_window.used_percentage // 0) | floor),
  (.cost.total_lines_added // 0),
  (.cost.total_lines_removed // 0)
] | .[]' 2>/dev/null)}")

# jq が失敗した (JSON が壊れている等) 場合は何も出さない
(( ${#fields} >= 16 )) || exit 0

local model=$fields[1] project=$fields[2] worktree=$fields[3]
local effort=$fields[4] fast=$fields[5] thinking=$fields[6]
local five_pct=$fields[7] five_reset=$fields[8] week_pct=$fields[9] week_reset=$fields[10]
local pr_number=$fields[11] pr_state=$fields[12] pr_url=$fields[13]
local -i pct=$fields[14] added=$fields[15] removed=$fields[16]

# 使用率に応じた色を REPLY に入れる。残りが少なくなるほど強い色にする
usage_color() {
  REPLY=$GREEN
  (( $1 >= 70 )) && REPLY=$YELLOW
  (( $1 >= 85 )) && REPLY=$RED
  return 0
}

local REPLY
usage_color $pct
local ctx_color=$REPLY

local -i filled=$(( pct / 10 ))
(( filled > 10 )) && filled=10
local bar=""
repeat $filled bar+="█"
repeat $(( 10 - filled )) bar+="░"

local out="${BLUE}${model}${RESET}"
# モデル設定。fast と think:off は既定と違うときだけ出る
local setting
for setting in $effort $fast $thinking; do
  out+=" ${NORMAL}${setting}${RESET}"
done
[[ -n $project ]] && out+="  ${NORMAL}${project}${worktree:+ [$worktree]}${RESET}"
out+="  ${ctx_color}${bar} ${pct}%${RESET}"
# レート制限。値が渡されないとき (最初の応答の前など) は出さない
if [[ -n $five_pct ]]; then
  usage_color $five_pct
  out+="  ${REPLY}5h ${five_pct}%${RESET}${five_reset:+ ${NORMAL}(→${five_reset})${RESET}}"
fi
if [[ -n $week_pct ]]; then
  usage_color $week_pct
  out+="  ${REPLY}7d ${week_pct}%${RESET}"
  # リセット日時は、残りが少なくなってから出す
  (( week_pct >= 70 )) && out+="${week_reset:+ ${NORMAL}(→${week_reset})${RESET}}"
fi
# 現在のブランチの PR。番号は OSC 8 のリンクにする
if [[ -n $pr_number ]]; then
  local pr_label="#${pr_number}" pr_color=$NORMAL
  [[ -n $pr_url ]] && pr_label=$'\033]8;;'"${pr_url}"$'\033\\'"${pr_label}"$'\033]8;;\033\\'
  case $pr_state in
    approved)          pr_color=$GREEN ;;
    pending)           pr_color=$YELLOW ;;
    changes_requested) pr_color=$RED ;;
  esac
  out+="  ${BLUE}${pr_label}${RESET}${pr_state:+ ${pr_color}${pr_state}${RESET}}"
fi
# 何も編集していないうちは行数を出さない
local changes=""
(( added > 0 ))   && changes+=" ${GREEN}+${added}${RESET}"
(( removed > 0 )) && changes+=" ${RED}-${removed}${RESET}"
[[ -n $changes ]] && out+=" $changes"

print -r -- "$out"
