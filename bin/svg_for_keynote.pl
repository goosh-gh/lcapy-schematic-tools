#!/usr/bin/env perl
# svg_for_keynote.pl
#
# Lcapy(schtex → PDF → pdftocairo -svg)で作った回路図の SVG を、
# Keynote に貼りやすい形に直すスクリプト。
#
#  1. 色を変える: 黒(線・文字)を --fg の色に、白の塗り(電解コンデンサの白抜きなど)を
#     --hollow の色にする。暗い背景のスライド用に、既定は fg=白・hollow=なし(透明)。
#  2. 文字の参照をほどく(--inline-glyphs、既定でオン): pdftocairo の SVG では文字が
#     <use xlink:href="#glyph-…"> で字形を参照している。これを字形の <path> に置き換え、
#     参照のない平らな SVG にする(Keynote の「分解」が通りやすくなることを期待したもの。
#     Keynote で分解できるかは未確認)。
#  3. 切り抜き(clipPath)を外す(--remove-clip、既定でオン): clipPath があると Keynote の
#     「分解」が効かない。外した SVG は、Keynote で 分解 → グループ解除 して線ごとに扱える
#     (2026-12-03、Keynote で確認)。
#
# 使い方:
#   perl svg_for_keynote.pl in.svg > out.svg                  # 白線・透明背景
#   perl svg_for_keynote.pl --fg '#000000' --hollow '#ffffff' in.svg > out.svg   # 色はそのまま
#   perl svg_for_keynote.pl --fg '#ffcc00' in.svg > out.svg   # 線を黄色に
#   perl svg_for_keynote.pl --no-inline-glyphs in.svg > out.svg
#   perl svg_for_keynote.pl --no-remove-clip in.svg > out.svg
#
# 前提: pdftocairo(poppler)の出力形式(色は rgb(0%, 0%, 0%) 形式、字形は <g id="glyph-…">)。

use strict;
use warnings;
use Getopt::Long;

our $VERSION = '0.1.0';   # lcapy-schematic-tools のバージョン

my $fg     = '#ffffff';
my $hollow = 'none';
my $inline = 1;
my $noclip = 1;
GetOptions(
    'fg=s'            => \$fg,
    'hollow=s'        => \$hollow,
    'inline-glyphs!'  => \$inline,
    'remove-clip!'    => \$noclip,
    'version'         => sub { print "svg_for_keynote.pl (lcapy-schematic-tools) $VERSION\n"; exit 0 },
) or die "usage: $0 [--fg COLOR] [--hollow COLOR] [--no-inline-glyphs] in.svg > out.svg\n";

my $file = shift or die "usage: $0 [--fg COLOR] [--hollow COLOR] in.svg > out.svg\n";
open my $fh, '<', $file or die "$file: $!\n";
my $svg = do { local $/; <$fh> };
close $fh;

# ---- 1. 色 -------------------------------------------------------------
my $black = qr/rgb\(\s*0%\s*,\s*0%\s*,\s*0%\s*\)|#000000|#000\b|black/;
my $white = qr/rgb\(\s*100%\s*,\s*100%\s*,\s*100%\s*\)|#ffffff|#fff\b|white/i;

# 白を先に置き換える(黒を先に白へ変えると、それがさらに白扱いされてしまうため)
my ($n_fg, $n_hollow) = (0, 0);
$n_hollow += $svg =~ s/(fill=")(?:$white)(")/$1$hollow$2/g;
$n_fg     += $svg =~ s/(stroke=")(?:$black)(")/$1$fg$2/g;
$n_fg     += $svg =~ s/(fill=")(?:$black)(")/$1$fg$2/g;

# ---- 2. 字形の参照をほどく ---------------------------------------------
my $n_inline = 0;
if ($inline) {
    # 字形の定義: <g id="glyph-0-1"> <path d="..."/> </g>
    my %glyph;
    while ($svg =~ /<g\s+id="(glyph-[^"]+)"\s*>(.*?)<\/g>/sg) {
        my ($id, $body) = ($1, $2);
        my @d = $body =~ /<path[^>]*\bd="([^"]*)"/g;
        $glyph{$id} = join ' ', @d;
    }

    # 文字の塗り色は、<use> を囲む <g fill="..."> から受け継がれる。
    # 置き換え後も同じ色になるよう、<path> には fill を付けず、囲みの <g> に任せる。
    $svg =~ s{<use\s+xlink:href="#(glyph-[^"]+)"\s+x="([^"]+)"\s+y="([^"]+)"\s*/>}{
        my ($id, $x, $y) = ($1, $2, $3);
        if (defined $glyph{$id} && length $glyph{$id}) {
            $n_inline++;
            qq{<path transform="translate($x,$y)" d="$glyph{$id}"/>};
        } else {
            '';   # 空白文字など、形のない字形
        }
    }ge;

    # 使われなくなった字形の定義を消す
    $svg =~ s{<g\s+id="glyph-[^"]+"\s*>.*?</g>\s*}{}sg;
}

# ---- 3. 切り抜き(clipPath)を外す --------------------------------------
# Keynote の「分解」は、clipPath を含む SVG を分解できない(2026-12-03 に確認:
# clipPath を外した版だけが分解・グループ解除できた)。
my $n_clip = 0;
if ($noclip) {
    $n_clip += $svg =~ s{<clipPath\b.*?</clipPath>\s*}{}sg;
    $svg =~ s{\s*clip-path="url\(#[^"]*\)"}{}g;
    $svg =~ s{<defs>\s*(?:<g>\s*</g>\s*)*</defs>\s*}{}s;   # 空になった defs
}

print $svg;
printf STDERR "色: 線・文字 %d 箇所 → %s、白の塗り %d 箇所 → %s / 文字の参照をほどいた数: %d / 外した切り抜き: %d\n",
    $n_fg, $fg, $n_hollow, $hollow, $n_inline, $n_clip;
