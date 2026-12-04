#!/usr/bin/env perl
# lcapy_preprocess.pl
#
# 1 つの .lcapy から、描画用と解析用のネットリストを作り分けて標準出力に書き出す。
# 元のファイルは変更しない(lcapy_live_preview.pl と lcapy_to_keynote_svg.sh が描画用を、
# 解析をするときは手で解析用を作って Lcapy に渡す)。
#
# ■ 行の印(どちらも Lcapy から見ればただのコメントなので、元のファイルもそのまま読める)
#   #draw: <行>   描画のときだけ使う行(例: ピン番号付きのチップ U1 chip4141 …)
#   #sim: <行>    解析のときだけ使う行(例: 計装アンプの inamp、電源、接地を 0 につなぐ配線)
#   印のない行    両方で使う
#
# ■ --mode draw(既定)
#   #draw: の行を有効にし、#sim: の行は捨てる。さらに描画全体の指定のうち、
#   ファイルに書かれていないものを補う(補う指定はファイルの最後に「;」で始まる 1 行として足す):
#     draw_nodes=connections   ●は 3 本以上がつながる点だけ
#     label_nodes=none         ノード名を表示しない
#     label_ids=false          部品名(R1 など)を表示しない
#     options=line width=1.0pt 線の太さ
#     preamble=\ctikzset{bipoles/thickness=1}\ctikzset{monopoles/ground/thickness=1}
#                              部品と接地記号の線を配線と同じ太さにする(circuitikz の既定は 2 倍)。
#                              preamble の値にはカンマを書けないので \ctikzset を 1 つずつ並べる
#   ファイルの描画指定の行(「;」で始まる行。「;;」の TikZ 行は除く)に書かれた指定が優先される。
#
# ■ --mode sim
#   #sim: の行を有効にし、#draw: の行は捨てる。描画の指定の行(「;」「;;」で始まる行)も捨てる。
#
# 使い方:
#   perl lcapy_preprocess.pl foo.lcapy > foo_draw.lcapy               # 描画用
#   perl lcapy_preprocess.pl --mode sim foo.lcapy > foo_sim.lcapy     # 解析用
#   perl lcapy_preprocess.pl --quiet foo.lcapy > tmp.lcapy            # 補った内容を表示しない
#
# 解析用の例(Python):
#   from lcapy import Circuit
#   c = Circuit(open('foo_sim.lcapy').read())
#   print(c['U1.r3'].V.dc)          # ノード U1.r3 の直流電圧

use strict;
use warnings;
use Getopt::Long;

our $VERSION = '0.1.0';   # lcapy-schematic-tools のバージョン

my ($mode, $quiet) = ('draw', 0);
GetOptions('mode=s' => \$mode, 'quiet' => \$quiet,
           'version' => sub { print "lcapy_preprocess.pl (lcapy-schematic-tools) $VERSION\n"; exit 0 })
    or die "usage: $0 [--mode draw|sim] [--quiet] file.lcapy > out.lcapy\n";
$mode =~ /^(draw|sim)$/ or die "--mode は draw か sim\n";
my $file = shift or die "usage: $0 [--mode draw|sim] [--quiet] file.lcapy > out.lcapy\n";

my @defaults = (
    [draw_nodes  => 'connections'],
    [label_nodes => 'none'],
    [label_ids   => 'false'],
    [options     => 'line width=1.0pt'],
    [preamble    => '\\ctikzset{bipoles/thickness=1}\\ctikzset{monopoles/ground/thickness=1}'],
);

open my $fh, '<', $file or die "$file: $!\n";
my @in = <$fh>;
close $fh;
$in[-1] .= "\n" if @in && $in[-1] !~ /\n\z/;

my $keep = $mode;                          # 有効にする印
my $drop = $mode eq 'draw' ? 'sim' : 'draw';
my ($n_keep, $n_drop) = (0, 0);
my @out;
for my $line (@in) {
    if ($line =~ /^#\s*$keep:\s?(.*\n)/) { push @out, $1; $n_keep++; next }
    if ($line =~ /^#\s*$drop:/)          { $n_drop++; next }
    if ($mode eq 'sim' && $line =~ /^\s*;/) { next }   # 描画の指定・TikZ 行
    push @out, $line;
}

my @msg;
push @msg, "#$keep: の行を $n_keep 行使用" if $n_keep;
push @msg, "#$drop: の行を $n_drop 行除外" if $n_drop;

if ($mode eq 'draw') {
    my %have;
    for my $line (@out) {
        next unless $line =~ /^\s*;(?!;)(.*)$/;
        for my $item (split /,/, $1) {
            $have{$1} = 1 if $item =~ /^\s*([A-Za-z_]+)\s*=/;
        }
    }
    my @add = map { "$_->[0]=$_->[1]" } grep { !$have{$_->[0]} } @defaults;
    if (@add) {
        push @out, '; ' . join(', ', @add) . "\n";
        push @msg, '描画の指定を補った: ' . join(', ', @add);
    }
}

print @out;
print STDERR join(' / ', @msg), "\n" if @msg && !$quiet;
