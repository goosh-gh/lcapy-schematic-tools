#!/usr/bin/env perl
# lcapy_live_preview.pl
#
# Lcapy 形式のネットリスト(.lcapy)を監視し、保存されるたびに
# schtex で PDF に描き直す「ライブプレビュー」スクリプト。
# テキストエディタで .lcapy を編集し、PDF ビューア(Skim 推奨:
# 「ファイルの変更をチェック」を有効にすると自動で再読み込みされる)で
# 回路図を見ながら作業するためのもの。
#
# 使い方:
#   perl lcapy_live_preview.pl trigger_left.lcapy          # 監視して描き直し続ける
#   perl lcapy_live_preview.pl --once trigger_left.lcapy   # 一回だけ描いて終了
#   perl lcapy_live_preview.pl --png trigger_left.lcapy    # PNG で出力
#
# 描く前に lcapy_preprocess.pl --mode draw を通す(元のファイルは変更せず、一時ファイルに書いて描く):
#   - 「#draw:」で始まる行を有効にし、「#sim:」で始まる行(解析専用)を除く
#   - 描画全体の指定(draw_nodes・label_nodes・label_ids・options・preamble)のうち
#     ファイルに書かれていないものを補う
#
# 必要なもの: Lcapy(pip install lcapy、schtex コマンドが入る)、
#             LaTeX(circuitikz を含むもの。MacTeX など)、
#             lcapy_preprocess.pl(このスクリプトと同じディレクトリ、または環境変数
#             LCAPY_PREPROCESS で指定)
# macOS では初回に出力ファイルを `open` で開く(--no-open で抑止)。

use strict;
use warnings;
$| = 1;   # ログを即時に出す
use Getopt::Long;
use File::Basename qw(fileparse);
use File::Temp qw(tempdir);
use FindBin qw($Bin);

our $VERSION = '0.1.0';   # lcapy-schematic-tools のバージョン

my ($once, $png, $no_open, $interval) = (0, 0, 0, 0.5);
GetOptions(
    'version'    => sub { print "lcapy_live_preview.pl (lcapy-schematic-tools) $VERSION\n"; exit 0 },
    'once'       => \$once,
    'png'        => \$png,
    'no-open'    => \$no_open,
    'interval=f' => \$interval,
) or die "usage: $0 [--once] [--png] [--no-open] [--interval sec] file.lcapy\n";

my $src = shift or die "usage: $0 [--once] [--png] [--no-open] file.lcapy\n";
-f $src or die "no such file: $src\n";

my ($base, $dir) = fileparse($src, qr/\.[^.]*/);
my $out = $dir . $base . ($png ? '.png' : '.pdf');

my $prep = $ENV{LCAPY_PREPROCESS} // "$Bin/lcapy_preprocess.pl";
-f $prep or die "lcapy_preprocess.pl が見つかりません: $prep\n";

# 描画用に前処理した版を一時ディレクトリに作る(描くたびに作り直す)
my $work = tempdir(CLEANUP => 1);
my $eff  = "$work/$base.lcapy";
my $reported = '';
sub make_effective {
    my $err = "$work/preprocess.err";
    if (system("perl '$prep' --mode draw '$src' > '$eff' 2> '$err'") != 0) {
        print STDERR "前処理(lcapy_preprocess.pl)に失敗:\n", `cat '$err'`;
        return 0;
    }
    my $msg = `cat '$err'`;
    if ($msg ne $reported) {          # 補った内容が変わったときだけ表示する
        print $msg if length $msg;
        $reported = $msg;
    }
    return 1;
}

sub render {
    return 0 unless make_effective();
    # schtex のエラー出力(Lcapy の配置警告や LaTeX エラー)はそのまま表示する
    my $status = system('schtex', $eff, $out);
    my $stamp = localtime;
    if ($status == 0) {
        print "[$stamp] OK  -> $out\n";
        return 1;
    }
    print STDERR "[$stamp] 失敗(schtex の終了コード ", $status >> 8,
                 ")。直前の PDF はそのまま残る\n";
    explain_latex_error();
    return 0;
}

# schtex は pdflatex のエラー内容を表示しないので、.tex を書き出して
# 自分で pdflatex にかけ、「!」で始まるエラー行と前後を表示する。
sub explain_latex_error {
    my $tmp = tempdir(CLEANUP => 1);
    my $tex = "$tmp/check.tex";
    if (system('schtex', $eff, $tex) != 0 || !-f $tex) {
        print STDERR "  (.tex の書き出し自体に失敗。上の Python のエラーがネットリストの問題)\n";
        return;
    }
    my $log = `cd '$tmp' && pdflatex -interaction=nonstopmode -halt-on-error check.tex 2>&1`;
    my @l = split /\n/, $log;
    for my $i (0 .. $#l) {
        next unless $l[$i] =~ /^!/;
        print STDERR "  LaTeX: $_\n" for @l[$i .. ($i + 3 > $#l ? $#l : $i + 3)];
        last;
    }
    print STDERR "  ヒント: ラベルの空白・カンマは l={...} で囲む。_ や \\mu などは \$...\$ の中に書く\n";
}

my $ok = render();
system('open', $out) if $ok && !$no_open && $^O eq 'darwin';
exit($ok ? 0 : 1) if $once;

print "監視中: $src (Ctrl-C で終了)\n";
my $last = (stat $src)[9];
while (1) {
    select(undef, undef, undef, $interval);
    my $m = (stat $src)[9];
    next unless defined $m;          # エディタが一時的にファイルを置き換えている最中
    next if $m == $last;
    $last = $m;
    render();
}
