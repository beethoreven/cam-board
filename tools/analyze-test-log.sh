#!/bin/bash
# 跑一個部分的測試；有失敗就把紀錄交給 Claude（claude -p）分析，印成一張表。
#
#   tools/analyze-test-log.sh core                     cam-board-core 的全部測試
#   tools/analyze-test-log.sh client test/x_test.dart  後面的參數原樣交給測試指令
#   tools/analyze-test-log.sh --log <紀錄檔>           不跑測試，分析一份現成的紀錄
#   加 --json：不印表格，印出 Claude 回的整個 JSON（給別的程式接）
#
# 結束碼：0 全部通過（不會呼叫 Claude）；1 有失敗而且分析完了；2 用法錯誤或分析沒成功。
# 需要已經登入的 claude 指令（claude auth status）和 jq。
set -u
# macOS 內建的 bash 3.2 在 UTF-8 的終端機下，變數後面直接接中文會出錯，固定用 C。
export LC_ALL=C

root="$(cd "$(dirname "$0")/.." && pwd)"
fvm="${FVM:-$HOME/.pub-cache/bin/fvm}"
[ -x "$fvm" ] || fvm=fvm
# 交給 Claude 的紀錄最多幾行：失敗的說明和最後的統計都在後面。
max_lines="${MAX_LINES:-1500}"

fail() { echo "$1" >&2; exit 2; }
usage() { sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//' >&2; exit 2; }

as_json=false
log=""
part=""
while [ $# -gt 0 ]; do
  case "$1" in
  --json) as_json=true; shift ;;
  --log) [ $# -ge 2 ] || usage; log="$2"; shift 2 ;;
  core | client | host) part="$1"; shift; break ;;
  *) usage ;;
  esac
done
command -v claude >/dev/null || fail "找不到 claude 指令"
command -v jq >/dev/null || fail "找不到 jq"

if [ -n "$log" ]; then
  [ -f "$log" ] || fail "找不到紀錄檔：${log}"
  what="紀錄檔 $(basename "$log")"
else
  [ -n "$part" ] || usage
  dir="$root/cam-board-$part"
  [ -d "$dir" ] || fail "找不到 ${dir}"
  if [ "$part" = core ]; then cmd="dart"; else cmd="flutter"; fi
  log="$(mktemp -t "cam-board-$part-test")"
  what="cam-board-$part 的測試"
  echo "== 跑 ${what}（紀錄存在 ${log}）" >&2
  # 先存檔再分析：claude -p 等前一個指令的輸出只等幾秒，不能直接接在測試後面。
  (cd "$dir" && "$fvm" "$cmd" test "$@") >"$log" 2>&1
  code=$?
  if [ $code -eq 0 ]; then
    echo "== 全部通過：$(tail -1 "$log" | sed 's/.*: //')" >&2
    exit 0
  fi
  echo "== 測試沒有全過（結束碼 ${code}），交給 Claude 分析" >&2
fi

schema='{
  "type": "object",
  "properties": {
    "summary": {"type": "string", "description": "一兩句話：幾個失敗、看起來是不是同一個原因"},
    "failures": {
      "type": "array",
      "items": {
        "type": "object",
        "properties": {
          "test": {"type": "string", "description": "測試的名稱"},
          "file": {"type": "string", "description": "測試檔的路徑，加上行號（知道的話）"},
          "expected": {"type": "string"},
          "actual": {"type": "string"},
          "cause": {"type": "string", "enum": ["程式", "測試", "環境", "不確定"]},
          "reason": {"type": "string", "description": "為什麼這樣判斷，一兩句話"}
        },
        "required": ["test", "file", "expected", "actual", "cause", "reason"]
      }
    }
  },
  "required": ["summary", "failures"]
}'

prompt="這是 ${what} 的輸出（最後 ${max_lines} 行）。列出每一個失敗的測試：名稱、測試檔、預期什麼、實際得到什麼，並判斷問題出在被測的程式、測試本身、執行環境，還是分不出來。需要時可以讀專案裡的檔案來判斷，但不要修改任何東西，也不要重跑測試。紀錄裡沒有失敗的測試時，failures 給空的陣列，並在 summary 說明紀錄為什麼不是成功的。"

# 只給讀檔和搜尋：沒有人可以按允許，其他需要確認的動作會直接被拒絕。
out="$(cd "$root" && tail -n "$max_lines" "$log" | claude -p "$prompt" \
  --output-format json --json-schema "$schema" --allowedTools "Read,Grep,Glob")"
[ -n "$out" ] || fail "claude 沒有回任何東西"

if $as_json; then
  echo "$out"
else
  # 沒有 structured_output 代表這一次沒有照格式回答（例如沒登入、被中斷）。
  if ! echo "$out" | jq -e '.structured_output' >/dev/null 2>&1; then
    echo "$out" | jq -r '.result // .' >&2
    fail "分析沒有成功"
  fi
  echo "$out" | jq -r '
    .structured_output as $s
    | "\n\($s.summary)\n",
      ($s.failures | to_entries[]
        | "[\(.key + 1)] \(.value.test)",
          "    檔案：\(.value.file)",
          "    預期：\(.value.expected)",
          "    實際：\(.value.actual)",
          "    判斷：\(.value.cause)。\(.value.reason)",
          ""),
      "接著問它：claude -p \"…\" --resume \(.session_id)",
      "這次分析估計花費：\(.total_cost_usd) 美元"'
fi
echo "$out" | jq -e '.structured_output' >/dev/null 2>&1 || exit 2
exit 1
