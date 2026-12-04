#!/bin/bash
# setup_lcapy_venv.sh
#
# Lcapy(ネットリスト→回路図・記号解析)と lcapy-gui(lcapy-tk)を、
# MacPorts の python3.12 で作る専用 venv(既定: ~/venv/lcapy)に入れ直すスクリプト。
#
# - venv は場所を移せない(中のスクリプトに絶対パスが埋め込まれる)ので、
#   場所を変えたいときは「消して作り直す」。このスクリプトは既存の venv があれば消してから作る。
# - Lcapy 1.26 は不要な依存 'importlib'(Python 2 時代のパッケージ)を宣言していて、
#   普通に pip install するとそのビルドで失敗する。そこで lcapy と lcapygui は --no-deps で入れ、
#   残りの依存を手で入れる。
# - 事前に MacPorts で次を入れておくこと(このスクリプトは sudo を使わない):
#     sudo port install python312 py312-tkinter texlive-pictures texlive-latex-extra
#
# 使い方:
#   bash setup_lcapy_venv.sh              # ~/venv/lcapy に作る
#   bash setup_lcapy_venv.sh /path/to/venv
#   (実行前に、別の venv が有効なら deactivate しておく)

set -euo pipefail

VERSION='0.1.0'   # lcapy-schematic-tools のバージョン
if [ "${1:-}" = "--version" ]; then
    echo "setup_lcapy_venv.sh (lcapy-schematic-tools) $VERSION"; exit 0
fi

VENV="${1:-$HOME/venv/lcapy}"
PY=/opt/local/bin/python3.12

if [ -n "${VIRTUAL_ENV:-}" ]; then
    echo "venv が有効になっています($VIRTUAL_ENV)。先に deactivate してから実行してください。" >&2
    exit 1
fi
[ -x "$PY" ] || { echo "$PY がありません(sudo port install python312)" >&2; exit 1; }
"$PY" -c 'import tkinter' 2>/dev/null \
    || { echo "tkinter がありません(sudo port install py312-tkinter)" >&2; exit 1; }

if [ -d "$VENV" ]; then
    echo "既存の $VENV を削除して作り直します"
    rm -rf "$VENV"
fi

mkdir -p "$(dirname "$VENV")"
"$PY" -m venv "$VENV"
PIP="$VENV/bin/pip"

"$PIP" install --upgrade pip setuptools wheel

# Lcapy 本体と、importlib 以外の依存
"$PIP" install --no-deps lcapy
"$PIP" install IPython matplotlib networkx numpy packaging property-cached scipy 'sympy>=1.10.1'

# lcapy-gui(lcapy-tk)と、その依存(PyPI の 'tk' は別物なので入れない)
"$PIP" install --no-deps lcapygui
"$PIP" install pillow pyshortcuts svgpath2mpl svgpathtools tkhtmlview

echo
echo "== 確認 =="
"$VENV/bin/python" -c 'import lcapy, lcapygui, tkinter; print("lcapy", lcapy.__version__, "/ lcapygui OK / tkinter OK")'
ls "$VENV/bin/schtex" "$VENV/bin/lcapy-tk"
for f in circuitikz.sty standalone.cls; do
    p=$(kpsewhich "$f" 2>/dev/null || true)
    if [ -n "$p" ]; then echo "$f: $p"; else echo "$f: 見つからない(TeX 側を確認)"; fi
done

echo
echo "完了。使うときは:  source $VENV/bin/activate"
echo "(activate せずに使うなら $VENV/bin/schtex と $VENV/bin/lcapy-tk を PATH の通った場所にリンク)"
