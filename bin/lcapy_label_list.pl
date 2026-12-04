#!/usr/bin/env perl
# lcapy_label_list.pl
#
# Lcapy の回路図(.lcapy)に出てくる文字(部品のラベル・注釈、チップのピン名と名前、
# 矢印付き配線のラベル)を、図の左から順に 1 行ずつ書き出すスクリプト。
# Keynote で文字を打ち直すときに、ここから貼り付けるためのもの。
#
# 並べ方: 文字が付いている部品(またはピン)の位置で、左から右へ。同じ横位置のものは上から下へ。
#   例: チップの左側のピン 1 RG, 2 -IN, 3 +IN, 4 V- はこの順に続けて並ぶ。
#   1 つの部品にラベル(l=)と注釈(a=)があれば、ラベル → 注釈の順。
# 位置は Lcapy が配置した結果を使う(lcapy_preprocess.pl --mode draw → schtex で TikZ を書き出して読む)。
# 文字の TeX の書き方は普通の文字に直す(\text{10 \textmu F} → 10 µF、$\Omega$ → Ω、$R_1$ → R1 など)。
#
# 使い方:
#   perl lcapy_label_list.pl foo.lcapy                  # 標準出力に書き出す
#   perl lcapy_label_list.pl foo.lcapy > foo_labels.txt
#
# 必要なもの: schtex(Lcapy の venv を activate しておく)、
#             lcapy_preprocess.pl(このスクリプトと同じディレクトリ、または環境変数 LCAPY_PREPROCESS で指定)

use strict;
use warnings;
use utf8;
use FindBin qw($Bin);
use File::Temp qw(tempdir);
use File::Basename qw(fileparse);

binmode STDOUT, ':encoding(UTF-8)';
binmode STDERR, ':encoding(UTF-8)';

our $VERSION = '0.1.0';   # lcapy-schematic-tools のバージョン
if (@ARGV && $ARGV[0] eq '--version') {
    print "lcapy_label_list.pl (lcapy-schematic-tools) $VERSION\n";
    exit 0;
}

my $src = shift or die "usage: $0 file.lcapy > labels.txt\n";
-f $src or die "ファイルがありません: $src\n";
my $prep = $ENV{LCAPY_PREPROCESS} // "$Bin/lcapy_preprocess.pl";
-f $prep or die "lcapy_preprocess.pl が見つかりません: $prep\n";

my ($base) = fileparse($src, qr/\.[^.]*/);
my $work = tempdir(CLEANUP => 1);
system("perl '$prep' --mode draw --quiet '$src' > '$work/$base.lcapy'") == 0
    or die "前処理に失敗しました\n";
system("schtex '$work/$base.lcapy' '$work/$base.tex' > '$work/schtex.log' 2>&1") == 0 && -f "$work/$base.tex"
    or die "schtex で TikZ を書き出せませんでした(perl lcapy_live_preview.pl --once $src で確認を)\n";

open my $fh, '<:encoding(UTF-8)', "$work/$base.tex" or die "$!\n";
my $tex = do { local $/; <$fh> };
close $fh;

# ノードの座標
my %xy;
while ($tex =~ /\\coordinate \(([^)]+)\) at \(([-\d.]+),([-\d.]+)\);/g) {
    $xy{$1} = [$2, $3];
}

# 中括弧の対応を取りながら、属性の値を取り出す
sub braced_value {
    my ($s, $pos) = @_;          # $pos は '{' の位置
    my $depth = 0;
    for my $i ($pos .. length($s) - 1) {
        my $c = substr($s, $i, 1);
        $depth++ if $c eq '{';
        $depth-- if $c eq '}';
        return substr($s, $pos + 1, $i - $pos - 1) if $depth == 0;
    }
    return substr($s, $pos + 1);
}

sub attr_values {                 # 部品の [ ... ] から l / a の値を順に(l → a)
    my ($opts) = @_;
    my (@l, @a);
    while ($opts =~ /(?:^|,)\s*([la])[\^_]?=/g) {
        my ($kind, $p) = ($1, pos($opts));
        my $v;
        if (substr($opts, $p, 1) eq '{') {
            $v = braced_value($opts, $p);
        } else {
            ($v) = substr($opts, $p) =~ /^([^,\]]*)/;
        }
        push @{ $kind eq 'l' ? \@l : \@a }, $v;
    }
    return (@l, @a);
}

sub plain {                       # TeX の書き方を普通の文字に
    my ($s) = @_;
    $s =~ s/\\text\{//g;
    $s =~ s/\\textmu\s*/µ/g;
    $s =~ s/\\textohm/Ω/g;
    $s =~ s/\\Omega/Ω/g;
    $s =~ s/\\mu\s*/µ/g;
    $s =~ s/\\,/ /g;
    $s =~ s/_\{([^}]*)\}/$1/g;
    $s =~ s/[_^]//g;
    $s =~ s/[\$\{\}]//g;
    $s =~ s/\s+/ /g;
    $s =~ s/^\s+|\s+$//g;
    return $s;
}

my @items;   # [x, y, 出現順, 文字]
my $seq = 0;

# 部品・配線: \draw[...] (n1) to [type, opts] (n2);
while ($tex =~ /\\draw(?:\[[^\]]*\])? \(([^)]+)\) to \[([^\n]*)\] \(([^)]+)\);/g) {
    my ($n1, $opts, $n2) = ($1, $2, $3);
    my @v = attr_values($opts) or next;
    next unless $xy{$n1} && $xy{$n2};
    my $x = ($xy{$n1}[0] + $xy{$n2}[0]) / 2;
    my $y = ($xy{$n1}[1] + $xy{$n2}[1]) / 2;
    push @items, [$x, $y, $seq++, plain($_)] for @v;
}

# ピン名とチップの名前: \draw[anchor=west] (U1@l1) node {1 RG};  \draw (U1@mid) node[...] {LT1167};
while ($tex =~ /\\draw(?:\[[^\]]*\])? \(([^)]+)\) node(?:\[[^\]]*\])? \{([^}]+)\};/g) {
    my ($n, $text) = ($1, $2);
    next unless $xy{$n};
    push @items, [$xy{$n}[0], $xy{$n}[1], $seq++, plain($text)];
}

# 左から右へ、同じ横位置は上から下へ(座標の誤差を見込んで 0.01 で丸める)
for my $it (sort { sprintf('%.2f', $a->[0]) <=> sprintf('%.2f', $b->[0])
                   || $b->[1] <=> $a->[1] || $a->[2] <=> $b->[2] } @items) {
    print $it->[3], "\n" if length $it->[3];
}
