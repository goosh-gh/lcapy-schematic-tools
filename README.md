# lcapy-schematic-tools

Version 0.1.0 (2026-12-05). See [Changes](Changes).

Perl and shell scripts for writing circuit schematics as text netlists for
[Lcapy](https://github.com/mph-/lcapy) (`.lcapy` files) and producing, from the
same file:

- a PDF/PNG drawing (with a live preview that redraws on every save),
- an SVG that Keynote can break apart into individually editable shapes,
- a list of the text labels in the drawing, ordered left to right,
- a netlist for circuit analysis with Lcapy.

[日本語版 README](README.ja.md)

![Strain-gauge bridge with an LT1167 instrumentation amplifier](docs/images/strain_bridge_lt1167_dip.png)

*`examples/strain_bridge_lt1167_dip.lcapy` drawn with `lcapy_live_preview.pl`.*

## Files

| File | What it does |
|---|---|
| `bin/lcapy_live_preview.pl` | Watches a `.lcapy` file and redraws it to PDF (or PNG) with `schtex` every time it is saved. On a LaTeX failure it prints the LaTeX error lines. |
| `bin/lcapy_to_keynote_svg.sh` | `.lcapy` → PDF → SVG → Keynote-ready SVG in one step. Intermediate files are created in a temporary directory and removed. |
| `bin/svg_for_keynote.pl` | Converts an SVG made by `pdftocairo -svg` for Keynote: recolours black to a chosen colour (white by default) and white fills to transparent, replaces glyph references (`<use>`) with paths, and removes `clipPath`. |
| `bin/lcapy_preprocess.pl` | Makes the drawing or the analysis netlist from one `.lcapy` file (see below) and adds default drawing options that are missing from the file. |
| `bin/lcapy_label_list.pl` | Writes the text labels of the drawing, one per line, ordered left to right (top to bottom at the same horizontal position), with TeX markup converted to plain text. |
| `bin/setup_lcapy_venv.sh` | Creates a Python virtual environment with Lcapy and lcapy-gui using MacPorts `python3.12`. |
| `examples/*.lcapy` | Example circuits. |
| `docs/lcapy_notes.ja.md` | Notes on writing `.lcapy` files (in Japanese). |

Comments and messages in the scripts are in Japanese. Every script prints its version with `--version`.

## Requirements

The scripts in this repository are written in Perl and shell. Drawing and analysis are
done by Lcapy, which is a Python package, so Python 3 is required as well.

- Perl 5 (core modules only)
- Python 3 with Lcapy (Lcapy provides the `schtex` command used by the scripts;
  the analysis example also uses Lcapy from Python)
- `pdflatex` with the `circuitikz` and `standalone` packages
- `pdftocairo` from poppler (for SVG output)

## Tested environments

| | macOS | Linux |
|---|---|---|
| Python | 3.12.16 (MacPorts), in a virtual environment made by `bin/setup_lcapy_venv.sh` | 3.13.18 |
| Lcapy | 1.26 | 1.26 |
| TeX | TeX Live 2026 (MacPorts), pdfTeX 1.40.29 | TeX Live 2023, pdfTeX 1.40.25 |
| poppler (`pdftocairo`) | 26.02.0 | 24.02.0 |
| Perl | 5.40.4 | 5.38.2 |

The Keynote steps (break apart and ungroup) were checked in Keynote on macOS in December 2026.

## Installing Lcapy

Lcapy 1.26 declares a dependency on the PyPI package `importlib`, which fails to build on
current Python, so `pip install lcapy` fails. Install `lcapy` with `--no-deps` and then
install its other dependencies.

### macOS with MacPorts (as tested)

```sh
sudo port install python312 py312-tkinter texlive-pictures texlive-latex-extra poppler
bash bin/setup_lcapy_venv.sh            # creates ~/venv/lcapy with /opt/local/bin/python3.12
source ~/venv/lcapy/bin/activate        # puts schtex on PATH
```

`bin/setup_lcapy_venv.sh` deletes and recreates the virtual environment, installs `lcapy`
and `lcapygui` with `--no-deps`, installs their remaining dependencies, and at the end
checks that `lcapy`, `lcapygui` and `tkinter` import, that `schtex` and `lcapy-tk` exist, and
that `circuitikz.sty` and `standalone.cls` are found by TeX. A different location can be
given as an argument: `bash bin/setup_lcapy_venv.sh /path/to/venv`.

### Other systems (the same steps by hand)

```sh
python3 -m venv ~/venv/lcapy
~/venv/lcapy/bin/pip install --upgrade pip setuptools wheel
~/venv/lcapy/bin/pip install --no-deps lcapy
~/venv/lcapy/bin/pip install IPython matplotlib networkx numpy packaging property-cached scipy 'sympy>=1.10.1'
source ~/venv/lcapy/bin/activate
kpsewhich circuitikz.sty standalone.cls  # both must be found
```

The `--no-deps` list above is the dependency list of Lcapy 1.26 without `importlib`.
pip then reports `lcapy 1.26 requires importlib, which is not installed`; Lcapy works without it.

## Usage

Keep all scripts in the same directory (they find each other there).

```sh
# live preview: redraw foo.pdf whenever foo.lcapy is saved
perl bin/lcapy_live_preview.pl foo.lcapy
perl bin/lcapy_live_preview.pl --once --png foo.lcapy     # draw once, PNG

# SVG for Keynote (white lines, transparent background) and the label list
bash bin/lcapy_to_keynote_svg.sh --labels foo.lcapy       # foo_keynote.svg, foo_labels.txt
bash bin/lcapy_to_keynote_svg.sh --fg '#000000' --hollow '#ffffff' foo.lcapy   # black lines

# label list only
perl bin/lcapy_label_list.pl foo.lcapy > foo_labels.txt
```

In Keynote, the SVG can be broken apart and ungrouped (Format → Shapes and Lines →
Break Apart, then Arrange → Ungroup). Text in the SVG consists of glyph outlines, so it
can be moved but not retyped; the label list is for retyping text in Keynote.

## One file for drawing and analysis

Lines can be marked for one purpose only. Both marks are comments for Lcapy, so the
file itself stays a valid netlist.

| Mark | Used for |
|---|---|
| `#draw: <line>` | drawing only (e.g. a chip drawn with pin numbers) |
| `#sim: <line>` | analysis only (e.g. an `inamp` model, sources, wires tying ground symbols to node 0) |
| none | both |

The drawing scripts use `lcapy_preprocess.pl --mode draw` automatically. For analysis:

```sh
perl bin/lcapy_preprocess.pl --mode sim foo.lcapy > foo_sim.lcapy
python3 -c "from lcapy import Circuit; c = Circuit(open('foo_sim.lcapy').read()); print(c['U1.r3'].V.dc)"
```

For `examples/strain_bridge_lt1167_dip.lcapy` this gives 2.5 V at the amplifier
output for a balanced bridge, and 2.1248 V when Gauge X1 is increased by 0.1 %
(gain 1 + 49.4 kΩ / 165 Ω).

## Default drawing options

When drawing, `lcapy_preprocess.pl` adds any of these options that the file does not
already set:

```
; draw_nodes=connections, label_nodes=none, label_ids=false, options=line width=1.0pt
; preamble=\ctikzset{bipoles/thickness=1}\ctikzset{monopoles/ground/thickness=1}
```

The original file is not changed; the scripts draw from a temporary copy.

## License

MIT License (see [LICENSE](LICENSE)). Lcapy itself is distributed under LGPL-2.1 and is
used here as an external program.
