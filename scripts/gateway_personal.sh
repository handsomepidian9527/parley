#!/bin/bash
# Owner only. Never source this file; run in a clean, transient Bash session.
[[ "${BASH_SOURCE[0]}" == "$0" ]] || return 2
set +x
set -eu
cd "$(dirname "$0")/.."
[[ -x target/debug/parley-gateway ]] || { echo '請先離線建置 parley-gateway。' >&2; exit 2; }
[[ $# == 2 && ($1 == mock || $1 == live) && ($2 == openai || $2 == anthropic || $2 == both) ]] || {
  echo '用法：bash scripts/gateway_personal.sh mock|live openai|anthropic|both' >&2; exit 2;
}
[[ -t 0 ]] || { echo '僅限本人在終端機輸入，不讀取檔案。' >&2; exit 2; }
unset OPENAI_API_KEY ANTHROPIC_API_KEY PARLEY_OPENAI_MODEL PARLEY_ANTHROPIC_MODEL PARLEY_TOKEN
export PARLEY_GATEWAY_UPSTREAM_MODE="$1" PARLEY_GATEWAY_PROVIDER="$2"
export PARLEY_RESERVE_MICROS=500000 PARLEY_LIMIT_MICROS=1000000
export PARLEY_EXPIRES=$(( $(date +%s) + 1800 ))
IFS= read -rsp '新的閘道限時憑證（自訂 24–512 個隨機英數字，不是 API Key）：' PARLEY_TOKEN; echo
export PARLEY_TOKEN
if [[ "$1" == live ]]; then
  read -rp "正式 API 依用量另計費，將啟用 $2。請輸入 API 確認：" ok
  [[ "$ok" == API ]] || exit 1
  if [[ "$2" != anthropic ]]; then
    IFS= read -rp 'OpenAI 模型 ID：' PARLEY_OPENAI_MODEL
    IFS= read -rsp 'OpenAI API Key：' OPENAI_API_KEY; echo
    export PARLEY_OPENAI_MODEL OPENAI_API_KEY
  fi
  if [[ "$2" != openai ]]; then
    IFS= read -rp 'Anthropic 模型 ID：' PARLEY_ANTHROPIC_MODEL
    IFS= read -rsp 'Anthropic API Key：' ANTHROPIC_API_KEY; echo
    export PARLEY_ANTHROPIC_MODEL ANTHROPIC_API_KEY
  fi
fi
exec target/debug/parley-gateway
