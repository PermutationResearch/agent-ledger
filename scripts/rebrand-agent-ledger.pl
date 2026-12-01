#!/usr/bin/env perl
# Re-applies the Agent Ledger naming on top of upstream beads_rust.
#
# Run from the repository root after merging upstream:
#   perl scripts/rebrand-agent-ledger.pl          # rewrite files in place
#   perl scripts/rebrand-agent-ledger.pl --check  # list files that would change, exit 1 if any
#
# What changes: names a person types or reads -- the `br` command, the
# `beads_rust` crate, `BR_*` environment variables, repository URLs, and
# references to the companion viewer (`bv`).
#
# What stays, because it is written to disk, hashed, or matched by other
# tools: the `.beads/` directory and its file names, `br.*` schema ids,
# `br:` hash domains, `.br-*` temp files, `br::` log targets, the default
# `br-` issue-id prefix, and upstream issue references such as
# `beads_rust#301` or `beads_rust-naul5`.
#
# LICENSE and the changelogs are never rewritten.
use strict;
use warnings;

my $check = grep { $_ eq '--check' } @ARGV;

my @include = (
    qr{^Cargo\.(toml|lock)$}, qr{^build\.rs$},   qr{^flake\.nix$},
    qr{^install\.sh$},        qr{^README\.md$},  qr{^AGENTS\.md$},
    qr{^src/},                qr{^benches/},     qr{^examples/},
    qr{^scripts/},            qr{^packaging/},   qr{^docs/},
    qr{^skills/},             qr{^\.github/},    qr{^\.claude/},
    qr{^tests/.*\.(rs|snap)$},
    qr{^fuzz/(Cargo\.toml|README\.md|fuzz_targets/)},
);
my @exclude = (
    qr{^scripts/rebrand-agent-ledger\.pl$},
    qr{^tests/(artifacts|doctor_fixtures)/},
    qr{\.(png|webp|jpg|gif|db|db-wal|db-shm|gz|zip|ico|wasm)$},
);

sub in_scope {
    my ($f) = @_;
    return 0 if grep { $f =~ $_ } @exclude;
    return scalar grep { $f =~ $_ } @include;
}

# Text held out of the rewrite, swapped for a placeholder and put back after.
my @held;
sub hold { push @held, $_[0]; return "\x{1}H" . $#held . "\x{2}"; }

# What may follow a command name that ends a clause.
my $CLAUSE_END = qr/[ \t]+[<\[]|[ \t]*$|[ \t]*[)|;&>`]/m;

# A Rust file that binds a variable named `br` or `bv`: `let br`, `(br, bd)`,
# `Some(br)`, `|br|`, `br: RunMetrics`.
my $RUST_BINDS_NAME = qr/\blet (?:mut )?b[rv]\b|[(,]\s*(?:mut |&(?:mut )?)?b[rv]\s*[,):]|\|\s*b[rv]\s*[|,]/;

# True when the text before a match on one Rust line ends inside a string
# literal (an odd number of unescaped quotes) or follows a `//` comment marker.
sub in_rust_text {
    my ($before) = @_;
    return 1 if $before =~ m{//};
    my $quotes = () = $before =~ /(?<!\\)"/g;
    return $quotes % 2;
}

# In a file that binds the name, a bare `br` may be the variable. It is the
# command when a flag or `'s` follows, when it sits in a string or comment,
# or when a word follows that Rust syntax could not put after a variable.
sub rust_line {
    my ($line) = @_;
    $line =~ s{(?<![\w./<:=#-])(br|bv)(?=([ \t]+--?[a-z]|'s\b)|([ \t]+[a-z])|$CLAUSE_END)}{
        my ($word, $sure, $word_follows, $before, $after) = ($1, $2, $3, $`, $');
        my $command = defined $sure
            || in_rust_text($before)
            || (defined $word_follows && $after !~ /^[ \t]+(?:as|in|if|else)\b/);
        $command ? ($word eq 'br' ? 'agl' : 'aglv') : $word;
    }ge;
    return $line;
}

sub rebrand {
    my ($text, $is_prose, $is_rust) = @_;
    local $_ = $text;
    @held = ();

    # --- hold: blocks marked to stay exactly as written -------------------
    s{(<!-- rebrand:keep -->.*?<!-- /rebrand:keep -->)}{hold($1)}gse;

    # --- hold: upstream history and on-disk identifiers -------------------
    s{((?:https?://)?github\.com/Dicklesworthstone/beads_(?:rust|viewer)/(?:issues|pull|discussions|commit)/[\w.#-]*)}{hold($1)}ge;
    s{\b(beads_rust#\d+)}{hold($1)}ge;
    s{\b(beads_rust-[a-z0-9]{3,5}(?:\.\d+)*)(?![\w-])}{hold($1)}ge;
    s{((?:issue[_-])?prefix\W{1,4})br\b}{$1 . hold('br')}ge;

    # --- repositories ------------------------------------------------------
    s{Dicklesworthstone/beads_rust}{PermutationResearch/agent-ledger}g;
    s{Dicklesworthstone/beads_viewer}{PermutationResearch/agent-ledger-viewer}g;
    s{(GITHUB_REPO_OWNER: &str = )"Dicklesworthstone"}{$1"PermutationResearch"}g;
    s{(GITHUB_REPO_NAME: &str = )"beads_rust"}{$1"agent-ledger"}g;
    # install.sh keeps the owner and the repository name in separate defaults.
    s{(\$\{OWNER:-)Dicklesworthstone\}}{$1PermutationResearch\}}g;
    s{(\$\{REPO:-)beads_rust\}}{$1agent-ledger\}}g;

    # --- product and crate names ------------------------------------------
    s{\bbeads_rust\b}{agent_ledger}g;
    s{\bBeadsRust}{AgentLedger}g;
    s{\bbeads-rust\b}{agent-ledger}g;
    s{\b[Bb]eads Rust\b}{Agent Ledger}g;
    s{\bbeads_viewer\b}{agent-ledger-viewer}g;

    # --- binaries ----------------------------------------------------------
    s{\bbr-wal-recover\b}{agl-wal-recover}g;
    s{\bCARGO_BIN_EXE_br\b}{CARGO_BIN_EXE_agl}g;
    s{(cargo_bin!?\()"br"}{$1"agl"}g;
    s{(Command::new\()"br"}{$1"agl"}g;
    s{^((?:name|default-run) = )"br"$}{$1"agl"}mg;
    s{(#\[command\(name = )"br"}{$1"agl"}g;
    s{(const BIN_NAME: &str = )"br"}{$1"agl"}g;
    s{(\btool: )"br"}{$1"agl"}g;
    # Places the program rebuilds or recognises its own command line from a
    # quoted name: "re-run this" hints, the leading word of a command path,
    # executables looked up on PATH, and generated shell completions. A bare
    # "br" elsewhere is the default issue-id prefix and stays.
    s{(vec!\[)"br"(\.to_string\(\)|\])}{$1"agl"$2}g;
    s{(walk\(&cmd, )"br"}{$1"agl"}g;
    s{(\b(?:segment|word) == )"br"}{$1"agl"}g;
    s{(\.(?:contains|join)\()"br"\)}{$1"agl")}g;
    s{(_clap_(?:dynamic_completer|complete)_)br\b}{$1agl}g;
    s{(#compdef )br\b}{$1agl}g;
    # release archives: br-1.2.3-linux_amd64.tar.gz, br-{VERSION}-..., br-${VERSION}-...
    s{\bbr-(?=v?\d+\.\d+\.\d+|\$?\{)}{agl-}g;

    # --- the command as people type and read it ---------------------------
    # argv arrays: ["br", "doctor", ...] including multi-line ones
    s{((?:\[|vec!\[)\s*)"br"(\s*,)}{$1"agl"$2}g;
    s{`br`}{`agl`}g;
    s{`bv`}{`aglv`}g;
    if ($is_rust && $text =~ $RUST_BINDS_NAME) {
        $_ = join "\n", map { rust_line($_) } split /\n/, $_, -1;
    } else {
        # `br <subcommand>`, `br --flag`, `br's`, `br <id>`, `(br)`, `br | jq`,
        # or `br` ending a line
        s{(?<![\w./<:=#-])br(?=[ \t]+(?:[a-z]|--?[a-z])|'s\b|$CLAUSE_END)}{agl}mg;
        s{(?<![\w./<:=#-])bv(?=[ \t]+(?:[a-z]|--?[a-z])|'s\b|$CLAUSE_END)}{aglv}mg;
    }
    s{\bbr\.exe\b}{agl.exe}g;
    if ($is_prose) {
        # Docs, shell and config files have no identifiers named `br`, so any
        # bare `br` there is the command: "br", [br], 'br', "use br."
        s{(?<![\w./<:=#-])br(?![\w/:=-]|\.\w)}{agl}g;
        s{(?<![\w./<:=#-])bv(?![\w/:=-]|\.\w)}{aglv}g;
    }

    # --- environment variables --------------------------------------------
    s{\bBR_(?=[A-Z])}{AGL_}g;
    s{\bBV_(?=[A-Z])}{AGLV_}g;

    s{\x{1}H(\d+)\x{2}}{$held[$1]}g;
    return $_;
}

my @files = grep { in_scope($_) } split /\0/, `git ls-files -z`;
my @changed;
for my $f (@files) {
    next unless -f $f && !-l $f;
    open my $in, '<:raw', $f or die "read $f: $!";
    my $old = do { local $/; <$in> };
    close $in;
    next if $old =~ /\0/;    # binary
    my $is_prose = $f =~ m{(\.(md|sh|bash|ps1|ya?ml|toml|nix|txt)|(^|/)(Makefile|Dockerfile))$} ? 1 : 0;
    my $new = rebrand($old, $is_prose, $f =~ /\.rs$/ ? 1 : 0);
    next if $new eq $old;
    push @changed, $f;
    next if $check;
    open my $out, '>:raw', $f or die "write $f: $!";
    print {$out} $new;
    close $out;
}

if ($check) {
    print "$_\n" for @changed;
    exit(@changed ? 1 : 0);
}
printf "rebranded %d of %d files in scope\n", scalar @changed, scalar @files;
