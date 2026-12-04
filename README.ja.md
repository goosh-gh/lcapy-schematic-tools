# lcapy-schematic-tools

バージョン 0.1.0(2026-12-05)。変更履歴は [Changes](Changes) を参照。

回路図を [Lcapy](https://github.com/mph-/lcapy) のテキストのネットリスト(`.lcapy` ファイル)で書き、
同じ 1 つのファイルから次のものを作る Perl とシェルのスクリプトです。

- PDF/PNG の回路図(保存のたびに描き直すライブプレビュー付き)
- Keynote で分解して線や記号を個別に編集できる SVG
- 図の中の文字を左から順に並べた一覧
- Lcapy で回路解析するためのネットリスト

[English README](README.md)

![ひずみゲージ・ブリッジと計装アンプ LT1167](docs/images/strain_bridge_lt1167_dip.png)

*`examples/strain_bridge_lt1167_dip.lcapy` を `lcapy_live_preview.pl` で描いたもの。*

## ファイル

| ファイル | すること |
|---|---|
| `bin/lcapy_live_preview.pl` | `.lcapy` を監視し、保存されるたびに `schtex` で PDF(または PNG)に描き直す。LaTeX で失敗したときは LaTeX のエラー行を表示する。 |
| `bin/lcapy_to_keynote_svg.sh` | `.lcapy` → PDF → SVG → Keynote 用 SVG を一度に行う。途中のファイルは一時ディレクトリに作って消す。 |
| `bin/svg_for_keynote.pl` | `pdftocairo -svg` で作った SVG を Keynote 用に直す。黒を指定の色(既定は白)に、白の塗りを透明にし、文字の参照(`<use>`)を図形に置き換え、`clipPath` を外す。 |
| `bin/lcapy_preprocess.pl` | 1 つの `.lcapy` から描画用または解析用のネットリストを作る(下記)。描画のときは、ファイルに書かれていない描画の既定指定を補う。 |
| `bin/lcapy_label_list.pl` | 図の文字を、左から右へ(同じ横位置は上から下へ)1 行ずつ書き出す。TeX の書き方は普通の文字に直す。 |
| `bin/setup_lcapy_venv.sh` | MacPorts の `python3.12` で、Lcapy と lcapy-gui を入れた Python の仮想環境を作る。 |
| `examples/*.lcapy` | 回路の例。 |
| `docs/lcapy_notes.ja.md` | `.lcapy` の書き方のメモ。 |

スクリプトのコメントと表示は日本語です。どのスクリプトも `--version` でバージョンを表示します。

## 必要なもの

このリポジトリのスクリプトは Perl とシェルで書かれています。描画と解析は Python のパッケージである Lcapy が行うので、Python 3 も必要です。

- Perl 5(標準モジュールのみ)
- Python 3 と Lcapy(スクリプトが使う `schtex` コマンドは Lcapy に含まれる。解析の例では Python から Lcapy を使う)
- `circuitikz` と `standalone` パッケージの入った `pdflatex`
- poppler の `pdftocairo`(SVG 出力用)

## 動作を確認した環境

| | macOS | Linux |
|---|---|---|
| Python | 3.12.16(MacPorts)。`bin/setup_lcapy_venv.sh` で作った仮想環境 | 3.13.18 |
| Lcapy | 1.26 | 1.26 |
| TeX | TeX Live 2026(MacPorts)、pdfTeX 1.40.29 | TeX Live 2023、pdfTeX 1.40.25 |
| poppler(`pdftocairo`) | 26.02.0 | 24.02.0 |
| Perl | 5.40.4 | 5.38.2 |

Keynote での操作(分解とグループ解除)は、2026 年 12 月に macOS の Keynote で確認しました。

## Lcapy の導入

Lcapy 1.26 は PyPI の `importlib` パッケージを依存として宣言しており、現在の Python ではそのビルドに失敗するため、`pip install lcapy` は失敗します。
`lcapy` を `--no-deps` で入れ、残りの依存を個別に入れます。

### MacPorts の macOS(確認した手順)

```sh
sudo port install python312 py312-tkinter texlive-pictures texlive-latex-extra poppler
bash bin/setup_lcapy_venv.sh            # /opt/local/bin/python3.12 で ~/venv/lcapy に作る
source ~/venv/lcapy/bin/activate        # schtex に PATH が通る
```

`bin/setup_lcapy_venv.sh` は仮想環境を消して作り直し、`lcapy` と `lcapygui` を `--no-deps` で入れ、残りの依存を入れます。
最後に、`lcapy`・`lcapygui`・`tkinter` が読み込めること、`schtex` と `lcapy-tk` があること、TeX から `circuitikz.sty` と `standalone.cls` が見つかることを確認します。
別の場所に作るときは引数で指定します: `bash bin/setup_lcapy_venv.sh /path/to/venv`。

### その他の環境(同じ手順を手で)

```sh
python3 -m venv ~/venv/lcapy
~/venv/lcapy/bin/pip install --upgrade pip setuptools wheel
~/venv/lcapy/bin/pip install --no-deps lcapy
~/venv/lcapy/bin/pip install IPython matplotlib networkx numpy packaging property-cached scipy 'sympy>=1.10.1'
source ~/venv/lcapy/bin/activate
kpsewhich circuitikz.sty standalone.cls  # 両方とも見つかること
```

上の依存の一覧は、Lcapy 1.26 の依存から `importlib` を除いたものです。
pip は `lcapy 1.26 requires importlib, which is not installed` と表示しますが、Lcapy はそれなしで動きます。

## 使い方

スクリプトはすべて同じディレクトリに置きます(互いをそこから探します)。

```sh
# ライブプレビュー: foo.lcapy を保存するたびに foo.pdf を描き直す
perl bin/lcapy_live_preview.pl foo.lcapy
perl bin/lcapy_live_preview.pl --once --png foo.lcapy     # 一度だけ、PNG で

# Keynote 用 SVG(白線・透明背景)と文字の一覧
bash bin/lcapy_to_keynote_svg.sh --labels foo.lcapy       # foo_keynote.svg、foo_labels.txt
bash bin/lcapy_to_keynote_svg.sh --fg '#000000' --hollow '#ffffff' foo.lcapy   # 黒線

# 文字の一覧だけ
perl bin/lcapy_label_list.pl foo.lcapy > foo_labels.txt
```

Keynote では、SVG を分解してグループ解除できます(フォーマット → 図形と線 → 分解、続けて 配置 → グループ解除)。
SVG の中の文字は字形の図形なので、動かすことはできますが打ち直しはできません。文字を Keynote で打ち直すときは、文字の一覧を使います。

## 描画と解析を 1 つのファイルで

行の頭に印を付けると、その行を片方の用途だけに使えます。どちらの印も Lcapy から見ればコメントなので、ファイルそのものも正しいネットリストのままです。

| 印 | 使う場面 |
|---|---|
| `#draw: <行>` | 描画のときだけ(例: ピン番号付きで描くチップ) |
| `#sim: <行>` | 解析のときだけ(例: `inamp` のモデル、電源、接地記号のノードを 0 につなぐ配線) |
| なし | 両方 |

描画用のスクリプトは自動で `lcapy_preprocess.pl --mode draw` を使います。解析には:

```sh
perl bin/lcapy_preprocess.pl --mode sim foo.lcapy > foo_sim.lcapy
python3 -c "from lcapy import Circuit; c = Circuit(open('foo_sim.lcapy').read()); print(c['U1.r3'].V.dc)"
```

`examples/strain_bridge_lt1167_dip.lcapy` では、ブリッジが釣り合っているときアンプ出力は 2.5 V、Gauge X1 を 0.1 % 増やすと 2.1248 V になります(ゲイン 1 + 49.4 kΩ / 165 Ω)。

## 描画の既定指定

描画のとき、`lcapy_preprocess.pl` は次の指定のうちファイルに書かれていないものを補います。

```
; draw_nodes=connections, label_nodes=none, label_ids=false, options=line width=1.0pt
; preamble=\ctikzset{bipoles/thickness=1}\ctikzset{monopoles/ground/thickness=1}
```

元のファイルは変更しません。スクリプトは一時的な写しから描きます。

## ライセンス

MIT License([LICENSE](LICENSE) を参照)。Lcapy 本体は LGPL-2.1 で配布されており、ここでは外部のプログラムとして使っています。
