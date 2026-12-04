#!/bin/bash
# lcapy_to_keynote_svg.sh
#
# Lcapy の回路図(.lcapy)から、Keynote で「分解 → グループ解除」して線ごとに編集できる
# SVG までを一気に作るスクリプト。
#
#   foo.lcapy --lcapy_preprocess.pl --mode draw--> 描画用 .lcapy --schtex--> PDF
#             --pdftocairo -svg--> SVG --svg_for_keynote.pl--> foo_keynote.svg
#
# 前処理: 「#draw:」の行を有効にし「#sim:」の行を除き、描画全体の指定のうちファイルに
# 書かれていないものを補う(元のファイルは変更しない)。
# 途中のファイル(描画用 .lcapy・PDF・SVG)は一時ディレクトリに作り、最後に消す(--keep-pdf で PDF を残す)。
# svg_for_keynote.pl の処理: 黒 → 白(--fg で変更可)、白の塗り → 透明(--hollow で変更可)、
# 文字の参照(<use>)を図形にほどく、切り抜き(clipPath)を外す(これがあると Keynote で分解できない)。
#
# 使い方:
#   bash lcapy_to_keynote_svg.sh foo.lcapy                    # → foo_keynote.svg(白線・透明背景)
#   bash lcapy_to_keynote_svg.sh --fg '#ffcc00' foo.lcapy     # 線を黄色に
#   bash lcapy_to_keynote_svg.sh --fg '#000000' --hollow '#ffffff' foo.lcapy   # 白い背景用(黒線のまま)
#   bash lcapy_to_keynote_svg.sh --keep-pdf foo.lcapy         # foo.pdf も残す
#   bash lcapy_to_keynote_svg.sh -o out.svg foo.lcapy         # 出力ファイル名を指定
#   bash lcapy_to_keynote_svg.sh --labels foo.lcapy           # 図の文字の一覧 foo_labels.txt も作る
#                                                             (lcapy_label_list.pl。左から順、同じ横位置は上から下)
#
# 必要なもの: schtex(Lcapy の venv を activate しておく)、pdftocairo(poppler)、
#             svg_for_keynote.pl・lcapy_preprocess.pl(このスクリプトと同じディレクトリ、
#             または環境変数 SVG_FOR_KEYNOTE・LCAPY_PREPROCESS で指定)

set -euo pipefail

usage() {
    echo "usage: $0 [--fg COLOR] [--hollow COLOR] [--keep-pdf] [--labels] [-o out.svg] file.lcapy" >&2
    exit 1
}

VERSION='0.1.0'   # lcapy-schematic-tools のバージョン

FG='#ffffff'
HOLLOW='none'
KEEP_PDF=0
LABELS=0
OUT=''
while [ $# -gt 0 ]; do
    case "$1" in
        --fg)       FG="${2:?--fg に色を指定}"; shift 2 ;;
        --hollow)   HOLLOW="${2:?--hollow に色を指定}"; shift 2 ;;
        --keep-pdf) KEEP_PDF=1; shift ;;
        --labels)   LABELS=1; shift ;;
        -o)         OUT="${2:?-o に出力ファイル名を指定}"; shift 2 ;;
        -h|--help)  usage ;;
        --version)  echo "lcapy_to_keynote_svg.sh (lcapy-schematic-tools) $VERSION"; exit 0 ;;
        -*)         echo "不明なオプション: $1" >&2; usage ;;
        *)          break ;;
    esac
done
[ $# -eq 1 ] || usage
SRC="$1"
[ -f "$SRC" ] || { echo "ファイルがありません: $SRC" >&2; exit 1; }

# 道具の確認
command -v schtex >/dev/null 2>&1 \
    || { echo "schtex がありません(source ~/venv/lcapy/bin/activate を忘れていないか)" >&2; exit 1; }
command -v pdftocairo >/dev/null 2>&1 \
    || { echo "pdftocairo がありません(sudo port install poppler)" >&2; exit 1; }
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONV="${SVG_FOR_KEYNOTE:-$HERE/svg_for_keynote.pl}"
[ -f "$CONV" ] || { echo "svg_for_keynote.pl が見つかりません: $CONV" >&2; exit 1; }
PREP="${LCAPY_PREPROCESS:-$HERE/lcapy_preprocess.pl}"
[ -f "$PREP" ] || { echo "lcapy_preprocess.pl が見つかりません: $PREP" >&2; exit 1; }

# 出力先(既定: 元のファイルと同じ場所に foo_keynote.svg)
DIR="$(dirname "$SRC")"
BASE="$(basename "$SRC")"
BASE="${BASE%.*}"
[ -n "$OUT" ] || OUT="$DIR/${BASE}_keynote.svg"

TMP="$(mktemp -d "${TMPDIR:-/tmp}/lcapy2svg.XXXXXX")"
trap 'rm -rf "$TMP"' EXIT

# 0. 描画用に前処理した .lcapy を作る
perl "$PREP" --mode draw "$SRC" > "$TMP/$BASE.lcapy"

# 1. .lcapy → PDF(Lcapy の配置の警告などはそのまま表示する)
if ! schtex "$TMP/$BASE.lcapy" "$TMP/$BASE.pdf"; then
    echo "schtex で失敗しました。perl lcapy_live_preview.pl --once $SRC で LaTeX のエラー行を確認できます" >&2
    exit 1
fi

# 2. PDF → SVG
pdftocairo -svg "$TMP/$BASE.pdf" "$TMP/$BASE.svg"

# 3. Keynote 用に直す
perl "$CONV" --fg "$FG" --hollow "$HOLLOW" "$TMP/$BASE.svg" > "$OUT"

if [ "$LABELS" -eq 1 ]; then
    LIST="${LCAPY_LABEL_LIST:-$HERE/lcapy_label_list.pl}"
    [ -f "$LIST" ] || { echo "lcapy_label_list.pl が見つかりません: $LIST" >&2; exit 1; }
    LCAPY_PREPROCESS="$PREP" perl "$LIST" "$SRC" > "$DIR/${BASE}_labels.txt"
    echo "文字の一覧: $DIR/${BASE}_labels.txt"
fi

if [ "$KEEP_PDF" -eq 1 ]; then
    cp "$TMP/$BASE.pdf" "$DIR/$BASE.pdf"
    echo "PDF: $DIR/$BASE.pdf"
fi
echo "出力: $OUT"
