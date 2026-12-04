# Lcapy による回路図(.lcapy)の作り方

回路図を Keynote のスクショではなく、テキストのネットリスト(.lcapy)でやり取りする。
接続はノード名で決まり、`;` から後ろは見た目の指定だけ。図は schtex(Lcapy 付属)で PDF/PNG にする。

- 確認環境: macOS + MacPorts python3.12 の venv(~/venv/lcapy)、Lcapy 1.26、lcapygui 0.94、TeX(circuitikz・standalone)
- 確認日: 2026-11-30〜12-01(5 章のピンの書き方・ピン間隔、4 章のラベル位置は 2026-12-01 に追記・確認)
- 再確認コマンド: `~/venv/lcapy/bin/python -c "import lcapy; print(lcapy.__version__)"` / `kpsewhich circuitikz.sty standalone.cls`

## 1. 環境

- 導入は `setup_lcapy_venv.sh` で行う(venv を作り直す。既存の venv があれば消す)。
  - Lcapy 1.26 は不要な依存 `importlib`(Python 2 時代のパッケージ)を宣言していて、普通に `pip install lcapy` するとそのビルドで失敗する。lcapy と lcapygui は `--no-deps` で入れ、残りの依存を手で入れる。
  - 事前に `sudo port install python312 py312-tkinter texlive-pictures texlive-latex-extra`。
  - venv は場所を移せない(中のスクリプトに絶対パスが入る)。移すときは消して作り直す。
- 使うとき: `source ~/venv/lcapy/bin/activate`(`schtex` と `lcapy-tk` が PATH に入る)。

## 2. 作業の流れ

1. `perl lcapy_live_preview.pl foo.lcapy` を起動する。保存のたびに PDF を描き直す(Skim で「ファイルの変更をチェック」をオンにすると自動で再読み込み)。
   - `--once` で一度だけ描く、`--png` で PNG 出力。
   - 失敗時は LaTeX のエラー行を表示する(schtex 自体は LaTeX のエラー内容を出さない)。
2. テキストエディタで .lcapy を直して保存する。
3. 一回だけなら `schtex foo.lcapy foo.pdf`。

既存の Keynote 図からの移行: スクショか PDF を Claude に渡して書き起こしてもらい、描き直した図を元の図と見比べて一度だけ確認する。以後は .lcapy が正本。

## 3. ファイルの決まり

- 拡張子は `.lcapy`。`.sch` にすると Mac が KiCad に渡して「ローダーがありません」になる(Lcapy は拡張子を問わない)。
- `#` で始まる行はコメント(日本語可)。回路の説明・部品の型番・ピン配置などはここに書く。
- 最後に描画全体の指定を書く:
  `; draw_nodes=connections, label_nodes=none, label_ids=false, options=line width=1.0pt`
  (●は 3 本以上がつながる点だけ、ノード名と部品名は表示しない、線の太さ)
- 部品と接地記号の線は、circuitikz の既定では配線の 2 倍の太さで、1pt の線だと接地記号の横線がくっつく。配線と同じ太さにするには
  `; preamble=\ctikzset{bipoles/thickness=1}\ctikzset{monopoles/ground/thickness=1}` を足す(preamble の値にはカンマを書けないので、\ctikzset を 1 つずつ並べる)。
- lcapy_live_preview.pl と lcapy_to_keynote_svg.sh は、これら 5 つの指定(draw_nodes・label_nodes・label_ids・options・preamble)のうちファイルに書かれていないものを自動で補ってから描く(lcapy_preprocess.pl --mode draw。前処理した版は一時ファイルに書き、元のファイルは変更しない)。ファイルに書いた指定(例: `options=line width=0.8pt`)はそのまま優先される。schtex を直接使うときは補われない。
- 線を太くするときは、同じ行に `options=line width=0.8pt` を足す(既定は 0.4pt。部品の記号も同じ比率で太くなる)。
  `options={line width=0.8pt}` と中括弧で囲むと効かない(2026-12-03 確認)。コマンドラインなら `schtex --options "line width=0.8pt" …`。

## 4. 部品の書き方

1 行 1 部品: `名前 ノード+ ノード- 値 ; 属性, 属性, ...`

| 用途 | 例 |
|---|---|
| 抵抗 | `R1 1 2 10e3 ; right, l={10 k$\Omega$}` |
| 電解コンデンサ(+ は最初のノード側) | `C1 3 2 0.47e-6 ; left, kind=electrolytic, l={0.47 $\mu$F}` |
| 電圧源 | `V1 1 0 3.3 ; down, l=3V3` |
| 配線 | `W 1 2 ; right=1.5` |
| 可変抵抗(2 端子、矢印付き) | `R1 下 上 350 ; up, variable, mirror, l^={500 $\Omega$}`(縦向きは `up, mirror` で矢印が右上向き。`down` だと右下向きになる。この組み合わせでは `l^=` が左) |
| 半固定抵抗(3 端子) | `RV1 上 下 ワイパー 50 ; down, l={50 $\Omega$}` |
| 計装アンプ(解析可) | `E1 out ref inamp ip im rg1 rg2 1 ; right, mirror, l=LT1167` |
| 外への端子(五角形) | `W P AIN0 ; right=0.5, output, l=AIN0`(入力側は `input`) |
| 接地記号 | `W c1 g1 ; down=0.3, ground` |
| 電源の矢印 | `W t2 v5 ; up=0.5, endarrow=tri, l=5V` |
| 注釈(ラベルの反対側に出る) | `Rx1 t1 A 350 ; down, l={Gauge X1}, a={BF350-3AA}` |
| 図から外す(ネットリストには残る) | `Rg rg1 rg2 165 ; ignore` |

- 値は数値だけで書く(`350`、`100e-9`)。単位は表示用のラベルの方に書く。電気的な値とラベルは別物なので、値を変えたら両方直す。
- 向きは `right / left / up / down`、長さは `right=2` のように付ける。
- ラベルの位置: 横向きの部品では `l^=` が上、`l_=` が下。`down` 向きの部品では `l^=` が右、`l_=` が左(縦向きの部品のラベルを右に出すときは `l^=`)。

### ダイオード・トランジスタ(見本: diodes_gallery.lcapy、transistors_gallery.lcapy。2026-12-03 確認)

| 用途 | 例 |
|---|---|
| ダイオード(アノード → カソードの順) | `D1 a k ; right, l=D` |
| ダイオードの種類 | `kind=zener` / `schottky` / `led` / `photo` / `tvs` / `bidirectional` など |
| NPN(ノード順 C B E) | `Q1 c b e npn ; right, l=2SC1815` |
| PNP | `Qpnp1 c b e pnp ; right` |
| MOSFET(ノード順 D G S) | `M1 d g s ; right, kind=nfet`(`pfet` / `nmos` / `pmos` など) |
| JFET(ノード順 D G S) | `J1 d g s ; right`(P チャネルは `Jpjf1`) |

- トランジスタは **`right` で描くとベース(ゲート)が左の標準の向き**になる(`down` だと横倒し)。
- 上下の端子の位置は種類で違う: npn は C が上、pnp は E が上、nfet は D が上、**pfet は S が上**(pmos は D が上で、pfet と逆)。
  逆につなぐと「The vertical schematic graph has a loop」になる。
- 種類の違うトランジスタを同じ上下の線につなぐときは、部品ごとに高さが違うので、線との間に長さ指定のない縦の配線(伸び縮みする)を入れる。

### 文字のフォントと大きさ(2026-12-04 確認)

TeX を経由するので、PDF・SVG の文字は字形の図形になり、Keynote でフォントやサイズを打ち替えることはできない
(SVG に本物の文字 `<text>` を入れると、Keynote は「サポートされていない部分」として文字を消し、分解もできなくなる)。
フォントと大きさは .lcapy の段階で決める:

```
; font=\fontfamily{phv}\selectfont\large
```

- `phv` は Helvetica(TeX Live に入っている)。大きさは `\small` / `\normalsize` / `\large` / `\Large`。
- 値のラベル(数字+単位)は Lcapy が数式として組むので、Helvetica にするには `\text{...}` で囲む: `l={\text{10 \textmu F}}`。
  `\textmu` を `\text{}` なしで書くと数式の中になって字が出ず、さらに LaTeX のログに µ の文字が残って schtex が UnicodeDecodeError で止まる。
- Ω は Helvetica にない(`\textohm` は ■ になる)。`l={\text{165 $\Omega$}}` と書き、Ω だけ数式用の字形にする。
- 配置の計算は文字の大きさを考えないので、文字を大きくしたら部品の間隔(`right=…`)を広げる。
- 端子の枠(`input` / `output`)は長いラベルが入りきらない。外とのつなぎは矢印付きの配線+ラベルにする:
  `W U1.r3 adc ; right=2, endarrow=tri, l^={Pico ADC}`(外から入る線は `W vp U1.r2 ; left=2, endarrow=tri, l_=5V`。左向きの線では `l_=` が上)。

### ラベルの規則(守らないと LaTeX が止まる)

- 空白・カンマを含むラベルは `l={...}` で囲む。`l=0.1\,\mu F` はカンマで `l=0.1\` と `\mu F` に分かれて失敗する。
- ギリシャ文字・添字は `$...$` の中に書く: `$\Omega$`、`$\mu$F`、`$R_1$`。

## 5. チップ(ピン番号付き)

DIP-8 は `chip4141`(左 4 本 l1〜l4 が上から下、右 4 本 r1〜r4 も上から下)。DIP の番号は左 1〜4、右は上から 8・7・6・5。

```
U1 chip4141 ; right=3, l=LT1167, pinlabels={l1=1 RG,l2=2 -IN,l3=3 +IN,l4=4 V-,r1=8 RG,r2=7 V+,r3=6 Out,r4=5 Ref}
W A U1.l3 ; right=6
W U1.r3 adc ; right=1, output, l={Pico ADC}
```

- ピンはノード名 `U1.l3` で参照する。番号は `pinlabels` の文字として入れる(番号表示の専用機能はない)。
- 端子記号付きの配線(`input` / `output` / `ground` など)をピンにつなぐときは、**ピンを 1 番目のノードに書く**: `W U1.l3 端子 ; left=1, output`。ピンを 2 番目にすると(`W 端子 U1.l3 ; right, input`)「Cannot split pin U1.l3」で止まる(端子記号は 2 番目のノード側に付くため)。端子記号のないただの配線(`W x U1.l3 ; right=1`)なら、ピンが 2 番目でも問題ない。
- ピンの間隔はチップの種類と大きさで決まる。縦の長さは大きさ(`right=N` の N)の 2 倍で、ピンの間隔は:

  | チップ | 大きさ | ピン間隔 |
  |---|---|---|
  | chip4141 | right=3 | 1.5 |
  | chip8181 | right=4 | 1 |
  | chip8181 | right=2 | 0.5 |

  チップの横幅を詰めたいときは大きさ(`right=N`)を小さくする(縦も同じ比率で縮む)。`aspect=` は縦横比を変えるが、0.7 にしたら縦に伸びて配置が崩れた。
  ピンに横向きの配線を何本もつなぎ、その先の部品どうしを縦の配線で結ぶときは、縦の長さ(`down=1` など)をこの間隔に合わせて明示する。合っていないと配置が崩れる。
- チップは描画専用で、電気解析はできない。描画と解析を 1 つのファイルで両立させるには、行の印で作り分ける(下の「描画用と解析用の作り分け」)。

### 描画用と解析用の作り分け(1 つのファイルで両方)(2026-12-04 確認)

行の頭に印を付け、lcapy_preprocess.pl で作り分ける。印の付いた行は Lcapy から見ればコメントなので、元のファイルもそのまま読める。

| 印 | 意味 | 例 |
|---|---|---|
| `#draw: ` | 描画のときだけ使う | `#draw: U1 chip4141 ; right=3, l=LT1167, pinlabels={…}` |
| `#sim: ` | 解析のときだけ使う | `#sim: E1 U1.r3 U1.r4 inamp U1.l3 U1.l2 U1.l1 U1.r1 1e6 0 24.7e3` |
| なし | 両方で使う | 抵抗・配線など |

```sh
perl lcapy_preprocess.pl --mode sim foo.lcapy > foo_sim.lcapy     # 解析用(描画の指定の行も除く)
python3 -c "from lcapy import Circuit; c=Circuit(open('foo_sim.lcapy').read()); print(c['U1.r3'].V.dc)"
```

描画(ライブプレビュー・Keynote 用 SVG)は自動で `--mode draw` が使われる。解析用に必要になる行:

- 計装アンプ: `E名 出力 Ref inamp +IN −IN RG端 RG端 Ad Ac Rf`。ゲインは 1 + 2Rf/RG(RG は RG 端子間につないだ抵抗)。
  **Ad は内部オペアンプの開ループ利得なので大きくする(1e6 など)**。1 にするとゲインが 1 になる。
  LT1167(ゲイン 1 + 49.4 kΩ/RG)は Rf = 24.7e3。チップのピン名(`U1.r3` など)をそのままノード名に使える。
- 電源: `#sim: Vs t2 0 5` のように、矢印で描いた電源のノードに電圧源を置く。
- 接地: 接地記号を付けたノード(`W c1 g1 ; down=0.3, ground` の g1 など)は、解析ではノード 0 とつながっていない。`#sim: W g1 0` で 0 につなぐ(`0_1` のような名前も 0 とは別のノード)。
- どこにもつながらないノードが残ると「The circuit graph is disjoint」で止まる。

例: strain_bridge_lt1167_dip.lcapy(ひずみゲージ・ブリッジ+LT1167、RG = 165 Ω)で、釣り合い時の出力 2.5 V、Gauge X1 を +0.1 % にすると 2.1248 V(手計算のゲイン 300.4 × ブリッジ出力 −1.249 mV と一致)。

### TikZ を直接書く(`;;` 行)

`;;` で始まる行は TikZ としてそのまま流し込まれる。チップの切り欠きの例(3 はチップの縦幅の半分=大きさ `right=3` の 3。チップの大きさを変えたら同じ数に直す):

```
;;\draw[thick] ([shift={(-0.5,3)}]U1@mid) arc (180:360:0.5);
```

## 6. 配線の交差(「またぐ」配線)

- ネットリストには何も書かない。別のノードどうしなら、図の上で線が重なっても非接続。
- `draw_nodes=connections` のもとでは、接続点には●が付き、ただの交差には付かない。半円のホップ記号は Lcapy にない。
- 4 本が一点に集まる接続は作らない(接続は T 字の 3 本にする)。十字は必ず交差と読める。

## 7. 配置のコツと既知の罠

- 配置は向きのヒントから自動計算される。崩れたら `right=N` などの長さを明示して揃える。
- 同じ回路の繰り返し(左右 2 ch など)を縦に並べて 1 枚にすると配置が崩れることがある。1 ch だけ描いて「右 ch も同一」とコメントに書く。
- `invisible` を付けた部品も配置計算には参加する(配置を崩すときは `ignore` を使う)。
- 外への端子に `implicit` を使うと lcapy-gui では矢印が出ない。`output` / `input` を使う。

## 8. lcapy-gui(lcapy-tk)について

実験版で、テキストで書いたファイルとの相性が悪い。主な道具はテキスト+ライブプレビューにし、GUI は眺める程度にとどめる。GUI で開くときの注意:

- `#` のコメント行や `;` だけの行があると落ちる(0.94 の不具合)。開くときは `grep -v '^[#;]' foo.lcapy > foo_gui.sch && lcapy-tk foo_gui.sch`。
- `l={...}` の中括弧がそのまま表示される(schtex では外れる)。
- 描画領域は既定で横 16 × 縦 10 グリッド。はみ出す場合は Preferences で xsize を広げる。

## 9. Keynote に貼る(線ごとに編集できる SVG)

確認日: 2026-12-03(Keynote で 分解 → グループ解除 まで確認)

```sh
bash lcapy_to_keynote_svg.sh foo.lcapy           # → foo_keynote.svg(白線・透明背景)
bash lcapy_to_keynote_svg.sh --fg '#000000' --hollow '#ffffff' foo.lcapy   # 白い背景用
bash lcapy_to_keynote_svg.sh --keep-pdf foo.lcapy                         # PDF も残す
bash lcapy_to_keynote_svg.sh --labels foo.lcapy                           # 文字の一覧 foo_labels.txt も作る
```

- `--labels`(または単独で `perl lcapy_label_list.pl foo.lcapy > foo_labels.txt`)は、図に出てくる文字(部品のラベル・注釈、ピン名、チップ名、矢印付き配線のラベル)を、図の左から順(同じ横位置は上から下)に 1 行ずつ書き出す。Keynote で文字を打ち直すときに貼り付ける用。位置は Lcapy の配置結果(TikZ の座標)から取り、TeX の書き方は普通の文字に直す(`\text{10 \textmu F}` → `10 µF`、`$\Omega$` → `Ω`)。

中でやっていること(途中の PDF・SVG は一時ディレクトリに作って消す):

```sh
schtex foo.lcapy foo.pdf
pdftocairo -svg foo.pdf foo.svg          # poppler 付属(pdf2svg は MacPorts にない)
perl svg_for_keynote.pl foo.svg > foo_keynote.svg
```

svg_for_keynote.pl は lcapy_to_keynote_svg.sh と同じディレクトリに置く(別の場所なら環境変数 SVG_FOR_KEYNOTE で指定)。

- svg_for_keynote.pl は、黒を白(`--fg` で変更可)、白の塗りを透明にし、文字の参照(`<use>`)を図形にほどき、切り抜き(clipPath)を外す。
- **clipPath が残っていると Keynote の「分解」が効かない**(外した版だけが分解できた)。
- Keynote: 挿入 → フォーマット → 図形と線 → 分解 → 配置 → グループ解除 で、線や記号を個別に扱える。文字は字形の図形になるので打ち直しはできない。
- Keynote 上での手直しは、.lcapy から描き直すと消える。直せるところは .lcapy の長さ指定で直し、Keynote では最後の仕上げだけにする。
- `schtex foo.lcapy foo.svg` で直接 SVG を出したいときは、`pdftocairo -svg "$1" "$2"` を呼ぶ `pdf2svg` という名前のラッパーを PATH に置く(Lcapy は `pdf2svg 入力 出力` で呼ぶ)。

## 10. KiCad・SPICE との関係

- KiCad で `.lcapy` は開けない。ネットリストから KiCad の回路図を起こす道もない(配置情報がないため)。
- 基板にする回路は KiCad が正本(`.kicad_sch` か、書き出した SPICE ネットリストを Claude に渡す)。議論・検討用の小さな回路は .lcapy が正本。
