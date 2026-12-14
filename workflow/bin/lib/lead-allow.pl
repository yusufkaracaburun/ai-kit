#!/usr/bin/env perl
# Parser behind hooks/lead-guard.sh: takes out of a Bash call what a lead may do.
#
#   lead-allow.pl <cwd>
#     masked call (lib/shell-mask.sh) on stdin. On stdout, split by \x1f, the call
#     and the same with quotes blanked and newlines as `;`, both without
#     - segments it has proven: writes inside the memo and temp dirs, `git add`
#       with literal files, `git commit` without -a, --amend or paths, `git push`
#       without force or delete, `git worktree remove`, `git branch -d`,
#       `gh issue create|edit|comment|close|reopen`, `gh pr create`, `gh pr merge`
#       without --delete-branch or --admin, `git tag`, `gh release create`, and a
#       project's one test file, lint, type check or release-it (check_allowed);
#     - coordination forms: a `gh api` sub-issue add, `env -u`
#       before gh, `open -a <browser> <url>`, read-only artisan verbs and a
#       `wrangler d1 execute` SELECT;
#     - redirects into those dirs, `>>` appends to the lead's docs (lead_doc),
#       `-X GET` of `gh api`, and heredoc bodies that
#       are data.
#     The hook judges what is left, so a segment this cannot prove stays denied.
#     Exit 1: the mask cannot be trusted for this call, nothing was taken out.
#
#   lead-allow.pl --bodies
#     raw call on stdin. On stdout, each \x1e-terminated, the body of every
#     command substitution (`$(...)`, backticks, `<(...)`), also inside double
#     quotes, unquoted heredocs and other substitutions. Exit 1 when a body does
#     not end, runs a `case` statement or holds a control character, or there are more than 8.
#
# Paths are judged as text and through symlinks that exist now; a link made
# earlier in the same call (`cp -R`) is not seen. Only $HOME, $TMPDIR and ~
# resolve. `git add` takes existing files, or a deleted one git tracks at that path.
use strict;
use warnings;
use Cwd ();

# Default action: SIGALRM ends perl even inside a regex; the hook then denies.
alarm 1;

if (($ARGV[0] // '') eq '--bodies') {
    my $s = do { local $/; <STDIN> } // '';
    my (@found, %seen);
    my $nest = 0;
    # where bash reads a reserved word: after an operator, a word that starts a command, or a function head
    my $command_word = qr/(?:^|[;&|(\n]|(?<![\w.-])(?:if|then|else|elif|while|until|do|time(?:\s+-p)?|coproc|!|\{)|\w\s*\(\s*\)|(?<![\w.-])function\s+[^\s;&|()]+)\s*\z/;
    my $fail = sub { exit 1 };
    my ($code, $quoted, $subst);
    # $(...) from $i (after the `$(`) to past its `)`; arithmetic $((...)) is no command.
    $subst = sub {
        my ($t, $i) = @_;
        my $arith = substr($t, $i, 1) eq '(' && substr($t, $i - 2, 1) eq '$';
        $nest++;
        my $end = $arith ? $quoted->($t, $i + 1, '))') : $code->($t, $i, ')');
        $nest--;
        push @found, substr($t, $i, $end - 1 - $i) if !$arith;
        return $end;
    };
    my $backtick = sub {
        my ($t, $i) = @_;
        my $j = $i;
        $j += substr($t, $j, 1) eq '\\' ? 2 : 1 while $j < length $t && substr($t, $j, 1) ne '`';
        $fail->() if $j >= length $t;
        (my $body = substr($t, $i, $j - $i)) =~ s/\\([\\`\$"])/$1/g;
        $nest++;
        $code->($body, 0, '');
        $nest--;
        push @found, $body;
        return $j + 1;
    };
    # double-quoted text, an unquoted heredoc body or arithmetic: only substitutions are live
    $quoted = sub {
        my ($t, $i, $until) = @_;
        my $depth = 0;
        while ($i < length $t) {
            my $c = substr($t, $i, 1);
            if    ($c eq '\\') { $i += 2 }
            elsif ($c eq '`') { $i = $backtick->($t, $i + 1) }
            elsif (substr($t, $i, 2) eq '$(') { $i = $subst->($t, $i + 2) }
            elsif ($until eq '"' && $c eq '"') { return $i + 1 }
            elsif ($until eq '))' && $c eq '(') { $depth++; $i++ }
            elsif ($until eq '))' && $c eq ')') { return $i + 2 if !$depth && substr($t, $i, 2) eq '))'; $depth--; $i++ }
            else { $i++ }
        }
        $fail->() if $until eq '))' || $until eq '"' && $nest;
        return $i;
    };
    # shell code from $i; with $until ')' it ends past the `)` that closes it
    $code = sub {
        my ($t, $i, $until) = @_;
        my ($depth, @here) = (0);
        while ($i < length $t) {
            my $c = substr($t, $i, 1);
            if ($c eq '\\') { $i += 2 }
            elsif ($c eq "'") { my $j = index($t, "'", $i + 1); $j < 0 ? ($nest ? $fail->() : return length $t) : ($i = $j + 1) }
            elsif (substr($t, $i, 2) eq "\$'") { pos($t) = $i + 2; $t =~ /\G(?:[^'\\]|\\.)*'/gcs or $nest ? $fail->() : return length $t; $i = pos($t) }
            elsif ($c eq '"') { $i = $quoted->($t, $i + 1, '"') }
            elsif ($c eq '`') { $i = $backtick->($t, $i + 1) }
            elsif (substr($t, $i, 2) =~ /^[\$<>]\(/) { $i = $subst->($t, $i + 2) }
            elsif ($c eq '#' && ($i == 0 || substr($t, $i - 1, 1) =~ /[\s;&|()]/)) { my $j = index($t, "\n", $i); $i = $j < 0 ? length $t : $j }
            elsif ($nest && $c eq "c" && substr($t, $i, 5) =~ /^case\s/ && substr($t, 0, $i) =~ $command_word) { $fail->() }
            elsif (substr($t, $i, 3) eq '<<<') { $i += 3 }
            elsif (substr($t, $i, 2) eq '<<') {
                pos($t) = $i;
                $t =~ /\G<<(-?)[ \t]*(?:'([^'\n]*)'|"([^"\n]*)"|\\([^\s;&|<>()]+)|([^\s;&|<>()'"]+))/gc or $fail->();
                push @here, [ $2 // $3 // $4 // $5, $1, defined $5 ];
                $i = pos($t);
            }
            elsif ($c eq "\n" && @here) {
                $i++;
                for (@here) {
                    my ($delim, $dash, $live) = @$_;
                    pos($t) = $i;
                    my $tabs = $dash ? '\t*' : '';
                    if ($t =~ /\G(.*?)^$tabs\Q$delim\E(?:\n|\z)/gcms) {
                        $quoted->($1, 0, '') if $live;
                        $i = pos($t);
                    }
                    else {
                        $fail->() if $nest;
                        $quoted->(substr($t, $i), 0, '') if $live;
                        return length $t;
                    }
                }
                @here = ();
            }
            elsif ($until eq ')' && $c eq '(') { $depth++; $i++ }
            elsif ($until eq ')' && $c eq ')') { return $i + 1 if !$depth--; $i++ }
            else { $i++ }
        }
        $fail->() if $until eq ')';
        return $i;
    };
    $code->($s, 0, '');
    @found = grep { /\S/ && !$seen{$_}++ } map { s/\n+\z//r } @found;
    exit 1 if @found > 8 || grep { /[\x00-\x08\x0b-\x1f]/ } @found;
    print map { "$_\x1e" } @found;
    exit 0;
}

my ($cwd) = @ARGV;
my $HOME = $ENV{HOME}   // '';
my $TMP  = $ENV{TMPDIR} // '';
my $q    = qr/"(?:[^"\\]++|\\.)*+"|'[^']*+'|\\./s;
my $cat = qr/\$\x04cat\x07+(?:<<-?\x07?'(\w+)'\x06(?:(?!\x06\g{-1}\x06).)*+\x06\g{-1}\x06|[\w.\/~-]+)\x05/s;

sub unmask { (my $s = shift) =~ tr/\x01-\x08/;&|()\n \t/; $s }
sub give_up { exit 1 }

my $m = do { local $/; <STDIN> } // '';

# --- heredocs, and what makes the mask untrustworthy -------------------------
my $reader = qr/^\s*(?:cat|tee|grep|jq|head|tail|wc|uniq|tr|cut|diff|gh\s+(?:issue|api|pr)|git\s+commit)(?!\S)/;
my ($depth, $all, $delim, $keep, @lines, @bodies, @data) = (0, '');
for my $line (split /\n/, $m, -1) {
    if (defined $delim) {
        my $body = $line =~ s/^(.*\x06)?(?=\t*\Q$delim\E$)//s ? $1 // '' : $line;
        if ($body eq $line) { $line = '' }
        (my $live = $body) =~ s/\\.//gs;
        push @bodies, $body;
        push @data, !$keep || $keep == 2 && $live !~ /\$\x04|`/;
        $line = "\x0e$#bodies\x0e$line";
        undef $delim;
    }
    my $open;
    (my $bare = $line) =~ s{($q)|(?<!<)<<(?!<)(?:-?[ \t]*(?:'([A-Za-z_]\w*)'|"([A-Za-z_]\w*)"|([A-Za-z_]\w*))(?=[\s;&|<>)]|$))?}{
        if (defined $1) { "\x0f" }
        else {
            my $d = $2 // $3 // $4;
            give_up() if defined $open || !defined $d;
            $open = defined $4 ? 2 : 0;
            $delim = $d;
            "\x10";
        }
    }ge;
    give_up() if $bare =~ /["']|\$\x0f/ || $bare =~ /(?:^|[\s;&|()])#.*[\x0f\x10`]/;
    for ($line =~ /($q)/g) {
        next if !/^"/ || /^"$cat"$/;
        s/\\.//gs;
        my $subst = () = /\$\x04/g;
        give_up() if ($subst || /`/) && /'/ || tr/\x04// != tr/\x05// && $subst
            || tr/`// % 2 || (() = /\$\{/g) > tr/}//;
    }
    if (defined $open) {
        my ($pre, $rest) = split /\x10/, $bare, 2;
        give_up() if $line =~ /\\\x06/ || $pre =~ /\(\(|\$\[|\$\{[^}]*$|\[[^\]]*$|\blet\b/;
        (my $flat = $bare) =~ s/\$\{\w+\}//g;
        my ($head) = $pre =~ /([^;&|]*)$/;
        my ($pipe) = $rest =~ /^((?:[<>]&|&>|[^;&|]|(?<!\|)\|(?!\|))*)/;
        my @cmds = split /\|/, "$head\x10$pipe", -1;
        $keep = $depth || $flat =~ /[(){}`]/ || $rest =~ /\|\s*$/ || grep({ $_ !~ $reader } @cmds) ? 1 : $open;
    }
    $all .= "$bare\n";
    $depth += ($bare =~ tr/(//) - ($bare =~ tr/)//);
    $line =~ s/(?<=[ \t])\\\x06/ /g;
    push @lines, $line;
}
$m = join "\n", @lines;
$all =~ s/\$\{\w+\}//g;
my $piped_group = $all =~ /(?:[)}]|\b(?:done|fi|esac)\b)[^\n]*?(?<!\|)\|(?!\|)|[<>]\(|\beval\b|\(\)|\bfunction\b/;
$m =~ s/\x0e(\d+)\x0e/$data[$1] && !$piped_group ? '' : $&/ge;

# --- paths -------------------------------------------------------------------
# A form that may move the directory or the variables in a way not followed here.
my $complex = $all =~ /`|\(\)|(?:^|[\n;&|(])\s*(?:if|then|else|elif|for|while|until|do|case|select|function|trap|\.|\{|\[\[)(?=\s)/
    || $all =~ /(?:^|[\s;&|()])(?:chdir|pushd|popd|alias|eval|source|command|builtin)(?=[\s;&|()])/
    || $m =~ /(?<![\$\{\w])(?:HOME|TMPDIR|CDPATH|IFS)\b/;
my $base  = $complex ? undef : $cwd;
my %value = $complex ? () : (HOME => $HOME, TMPDIR => $TMP);
# Plain assignments earlier in this call; only redirects and the write forms but rm and cp read them.
our (%vars, $use_vars);

# The text of a word when that is certain, else nothing.
sub expand {
    my ($w) = @_;
    my $t = '';
    while ($w =~ /\G(?:'([^']*)'|"([^"\\`]*)"|([^'"\\`]+)|.)/gcs) {
        my $p = $1 // $2 // $3 // return;
        if (!defined $1) {
            my $unquoted = defined $3;
            return if $unquoted && $p =~ /[\[\]<>!#^]|(?<!\$)\{|\{(?!\w+\})/;
            $p =~ s{^~(?=/|$)}{$value{HOME} // "\0"}e if $unquoted && $t eq '';
            my $sure = 1;
            $p =~ s{\$(?:\{(\w+)\}|(\w+))}{
                my $v = $value{ $1 // $2 } // ($use_vars ? $vars{ $1 // $2 } : undef) // '';
                $sure = 0 if $v eq '' || $unquoted && $v =~ /\s/;
                $v;
            }ge;
            return if !$sure || $p =~ /\$/;
        }
        $t .= $p;
    }
    $t = unmask($t);
    return $t =~ m{^[\w .,/+\@:=%*?\x80-\xff-]+$} && $t !~ /\n/ ? $t : ();
}

sub absolute {
    my ($t) = @_;
    my $p = $t =~ m{^/} ? $t : "$base/$t";
    $p =~ s{/(?:\.?/)+}{/}g;
    $p =~ s{(?<=.)/\.?$}{};
    return $p;
}

# The path behind its symlinks; the part that does not exist yet stays as text.
sub real {
    my ($up, $rest) = (shift, '');
    $rest = $1 . $rest while !-l $up && !-e _ && $up =~ s{(/[^/]+)$}{};
    my $real = Cwd::realpath($up eq '' ? '/' : $up);
    return defined $real ? ($real eq '/' ? '' : $real) . $rest : undef;
}

my @roots = map { my ($r, $level) = @$_; $r =~ s{/+$}{}; ([ $r, $level ], [ real($r) // $r, $level ]) }
    grep { $_->[0] =~ m{^/[^/]} } [ '/tmp', 3 ], [ '/private/tmp', 3 ], [ $TMP, 3 ], [ "$HOME/.claude", 2 ];

# Below a temp dir (also _temp at the repo root) 3, below a memo dir 2, such a dir itself (or one between them) 1, outside 0.
# A research note (.agents/research/<topic>/<name>.md) counts as memo in the session's repo.
sub level {
    my ($p) = @_;
    my $level = $p =~ m{/(?:\.agents/memory|\.planning)(/.+)?$} ? defined $1 ? 2 : 1 : 0;
    if (!$level && $p =~ m{/\.agents/research(?:/[^/]+(/[^/]+\.md)?)?$}) {
        my $note = defined $1;
        $level = in_repo($p) ? $note ? 2 : 1 : 0;
    }
    if (!$level && $p =~ m{/_temp(?:/|$)}) {
        my ($real) = in_repo($p);
        $level = defined $1 ? 3 : 1 if defined $real && $real =~ m{^\Q${\ repo_top()}\E/_temp(/.+)?$};
    }
    for (@roots) {
        my ($root, $here) = @$_;
        return 1 if $p eq $root || index($root, "$p/") == 0 && grep { index($p, "$_->[0]/") == 0 } @roots;
        $level = $here if index($p, "$root/") == 0 && (!$level || $here < $level);
    }
    return $level;
}

sub inside {
    my ($t) = @_;
    return 0 if !defined $t || $t =~ m{(?:^|/)\.\.(?:/|$)} || length $t > 4096 || $t !~ m{^/} && !defined $base;
    my $p = absolute($t);
    # a second account's memo dir, only through its link into ~/.claude/projects
    if ($HOME =~ m{^/[^/]} && $p =~ m{^\Q$HOME\E/\.claude-hazarfan/projects/[^/]+/memory/.}) {
        my ($real, $projects) = (real($p), real("$HOME/.claude/projects"));
        return defined $real && defined $projects && index($real, "$projects/") == 0 ? 2 : 0;
    }
    my $level = level($p) or return 0;
    my $there = level(real($p) // return 0);
    return $there < $level ? $there : $level;
}

# --- segments ----------------------------------------------------------------
my %options = (
    mkdir => qr/^-[pv]+$/, touch => qr/^-[acm]+$/, cp => qr/^-[aRrpfnvPLHi]+$/,
    rm    => qr/^(?:-[rRfvdi]+|--recursive|--force)$/,
);
my $delim_re = qr{([/|\#,\@:])};
my $addr     = qr{(?:\d+|\$|/(?:[^/\\\n]|\\.)*+/)};
my $sed_one  = qr{(?:$addr(?:,$addr)?)?(?:s$delim_re(?:(?!\g{-1})[^\\\n]|\\.)*+\g{-1}(?:(?!\g{-1})[^\\\n]|\\.)*+\g{-1}[gpIi0-9]*|[dp])};
my $sed_script = qr{^\s*$sed_one(?:\s*;\s*$sed_one)*\s*;?\s*$|^$addr[aic]\\\n[^\n]*(?<!\\)\n?$}s;

# A sed script without a command or flag that writes another file or runs one (w, W, e,
# s///w, s///e); a form this does not read counts as unsafe.
sub sed_safe {
    my ($s) = @_;
    # a bracket expression is one atom, so a delimiter inside it does not end the regex
    my $br = qr{\[\^?\]?(?:\[:\w+:\]|[^]\n])*\]};
    my $re = qr{/(?:$br|[^/\\\n]|\\.)*/I?}s;
    my $addr = qr{(?:\d+|\$|$re)(?:\s*,\s*(?:\d+|\$|[+~]\d+|$re))?\s*!?\s*};
    while (1) {
        $s =~ /\G[\s;}]*/gc;
        return 1 if (pos($s) // 0) >= length $s;
        $s =~ /\G$addr/gc;
        next if $s =~ m{\G(?:\{|s([^\\\n])(?:$br|(?!\1)[^\\]|\\.)*\1(?:(?!\1)[^\\]|\\.)*\1[gpIi0-9]*|y([^\\\n])(?:(?!\2)[^\\]|\\.)*\2(?:(?!\2)[^\\]|\\.)*\2)}gcs;
        next if $s =~ /\G(?:[aic](?:[^\\\n]|\\.)*|[btT:][^;\n]*|[rR][^\n]*|[dDpPnNgGhHxlqQ=zF])/gcs;
        return 0;
    }
}

# One memo file (not a temp one), so any sed or perl script may edit it.
sub memo_file {
    my ($t) = expand(shift);
    return defined $t && $t !~ /[*?]/ && inside($t) == 2;
}

sub writes_inside {
    my ($cmd, @w) = @_;
    local $use_vars = $cmd !~ /^(?:rm|cp)$/;
    if ($cmd eq 'sed') {
        my ($edits, $script, $plain, @files) = (0, undef, 1);
        while (defined(my $w = shift @w)) {
            if ($w =~ /^-i(?:\.\w+)?$/) { $edits = 1; shift @w if @w && $w[0] =~ /^(?:''|"")$/; next }
            next if $w =~ /^-[nEr]+$/;
            if ($w eq '-e' || !defined $script && $w !~ /^-/) {
                $w = shift @w // return if $w eq '-e';
                return if $w !~ /^(?:'([^']*)'|"([^"\\\$`]*)"|([^'"\\\$`]+))$/;
                $script = unmask($1 // $2 // $3);
                $plain = 0 if $script !~ $sed_script;
                return if !sed_safe($script);
                next;
            }
            return if $w =~ /^-/;
            push @files, $w;
        }
        return if !$edits || !defined $script || !@files || grep {/[*?]/} @files;
        return $plain ? !grep { (inside(expand($_)) // 0) < 2 } @files : @files == 1 && memo_file($files[0]);
    }
    if ($cmd eq 'perl') {
        my ($edits, $loop, $script, @files) = (0, 0);
        while (defined(my $w = shift @w)) {
            if (my ($opts, $e) = $w =~ /^-(?:0[0-7]*)?([lnpi]*)(e?)$/) {
                # perl reads what follows -i in a cluster as a backup suffix (-pie: suffix e)
                return if $w eq '-' || $opts =~ /i/ && $w !~ /i$/;
                $edits ||= $opts =~ /i/;
                $loop  ||= $opts =~ /[np]/;
                next if !$e;
                $script = shift @w // return;
                return if $script !~ /^(?:'[^']*'|"[^"\\\$`]*")$/;
                next;
            }
            return if $w =~ /^-/;
            push @files, $w;
        }
        return $edits && $loop && defined $script && @files == 1 && memo_file($files[0]);
    }
    my $flags = $options{$cmd} or return;
    my ($needed, @args) = ($cmd eq 'rm' ? 2 : 1);
    while (@w && $w[0] =~ /^-/) {
        my $w = shift @w;
        last if $w eq '--';
        return if $w !~ $flags;
        $needed = 3 if $cmd eq 'rm' && $w =~ /^-[^-]*[rR]|^--r/;
    }
    for (@w) {
        my ($t) = expand($_);
        return if !defined $t || $t =~ /^-/;
        return if $t =~ /[*?]/ && ($cmd !~ /^(?:rm|cp)$/ || $t !~ m{^(?:[^*?]*/)?(?!\.)[^/]+$});
        push @args, $t;
    }
    return if @args < ($cmd eq 'cp' ? 2 : 1);
    if ($cmd eq 'cp') {
        my $target = pop @args;
        return if $target =~ /[*?]/ || !inside($target);
        return !grep { my ($name) = m{([^/]+)/*$}; ($name // '*') !~ /[*?]|^\.\.?$/ && !inside("$target/$name") } @args;
    }
    return !grep { inside($_) < $needed || /[*?]/ && inside(m{^(.*)/} ? $1 : '.') < $needed } @args;
}

sub literal {
    my ($w) = @_;
    return if $w =~ /[\$~`*?\[\]{}\\]/;
    my ($t) = expand($w);
    return defined $t && $t !~ /^[-:]/ ? $t : ();
}

sub git_allowed {
    my @w = @_;
    my $dir = $base;
    if (@w && $w[0] eq '-C') {
        ($dir) = literal($w[1] // '');
        return if !defined $dir || $dir !~ m{^/};
        splice @w, 0, 2;
    }
    my $verb = shift @w // '';
    return commit_allowed(\@w) if $verb eq 'commit';
    return push_allowed(\@w)   if $verb eq 'push';
    return tag_allowed(@w)     if $verb eq 'tag';
    if ($verb eq 'add') {
        shift @w if @w && $w[0] eq '--';
        return if !@w;
        for (@w) {
            my ($f) = literal($_);
            return if !defined $f || $f =~ m{(?:^|/)\.{0,2}$};
            $f = defined $dir ? "$dir/$f" : return if $f !~ m{^/};
            return if !-f $f && (-e _ || !tracked_file($dir // return, $f));
        }
        return 1;
    }
    my $sub = shift @w // '';
    return if !@w || grep { !defined literal($_) } @w;
    return $verb eq 'worktree' && $sub eq 'remove' && @w == 1 || $verb eq 'branch' && $sub eq '-d';
}

# A file git tracks at that exact path; a deleted directory lists more or other paths.
sub tracked_file {
    my ($dir, $f) = @_;
    open(my $git, '-|', 'git', '-C', $dir, 'ls-files', '-z', '--', $f) or return;
    my @files = split /\0/, do { local $/; <$git> } // '';
    close $git or return;
    return @files == 1 && absolute("$dir/$files[0]") eq absolute($f);
}

# A message as quoted words, literal text or `-` (stdin); substitutions are judged per segment.
sub message { my ($v) = @_; defined $v && ($v eq "-" || $v =~ /^(?:$q)+$/ || defined literal($v)) }

# The staged tree only: no -a, --amend, --no-verify or paths.
sub commit_allowed {
    my @w = @{ shift() };
    while (defined(my $w = shift @w)) {
        if ($w =~ /^(?:-[sqv]*[mF]|--(?:message|file))$/) { message(shift @w) or return; next }
        if ($w =~ /^(?:-[sqv]*[mF]|--(?:message|file)=)(.+)$/) { message($1) or return; next }
        return if $w !~ /^(?:-[sqv]+|--(?:signoff|quiet|verbose))$/;
    }
    return 1;
}

# No force, delete, mirror or prune, a remote by name, no `+` and no empty side of a `:` refspec.
sub push_allowed {
    my $remote = 0;
    for (@{ $_[0] }) {
        next if /^(?:-[uqv]+|--(?:set-upstream|quiet|verbose|tags|follow-tags))$/;
        my ($t) = literal($_);
        return if !defined $t || $t =~ /^\+/ || $t =~ /:/ && $t !~ /^[^:]+:[^:]+$/ || !$remote++ && $t !~ /^[\w.-]+$/;
    }
    return 1;
}

# One new tag, plain or annotated with a message: no delete, force or sign.
sub tag_allowed {
    my ($name, $annotate, $msg) = ('', 0, 0);
    while (defined(my $w = shift)) {
        if    ($w eq '-a')                          { $annotate++ }
        elsif ($w eq '-m')                          { $msg++; message(shift) or return }
        elsif ($name eq '' && defined literal($w)) { $name = $w }
        else                                        { return }
    }
    return $name ne '' && $annotate < 2 && $msg < 2;
}

# --- one test file, lint or type check, release of the project ----------------
my %node = map { $_ => 1 } qw(vitest jest eslint tsc prettier release-it);
my %php  = map { $_ => 1 } qw(pest phpunit pint phpstan);

# The positional words when every flag is in $ok and every word is literal.
sub args {
    my ($ok, @w) = @_;
    my @pos;
    for (@w) {
        if (/^-/) { return if !/^(?:$ok)$/ }
        else      { return if !defined literal($_); push @pos, $_ }
    }
    return \@pos;
}

# The top of the repository the call runs in, behind its symlinks.
my $top;
sub repo_top {
    $top //= do {
        open(my $git, '-|', 'git', '-C', $cwd, 'rev-parse', '--show-toplevel') or return;
        chomp(my $t = <$git> // '');
        close $git && $t ne '' ? Cwd::realpath($t) // '' : '';
    };
    return $top ne '' ? $top : ();
}

# The path behind its symlinks when that stays inside the repository.
sub in_repo {
    my ($t) = @_;
    return if $t =~ m{(?:^|/)\.\.(?:/|$)};
    $t = defined $base ? "$base/$t" : return if $t !~ m{^/};
    my ($real, $repo) = (real($t), repo_top());
    return defined $real && defined $repo && index($real, "$repo/") == 0 ? $real : ();
}

# An existing file inside that repository, no directory, with `test` or `spec` in its name.
sub test_file {
    my ($t) = literal(shift // '');
    return if !defined $t || $t !~ m{(?:^|/)[^/]*(?:test|spec)[^/]*$}i;
    my ($real) = in_repo($t);
    return defined $real && -f $real;
}

# CONTEXT.md, docs/decisions.md, docs/roadmap.md or docs/adr/*.md at the repository root, or a CHANGELOG.md in HEAD.
sub lead_doc {
    my ($real) = in_repo(shift);
    return if !defined $real;
    my $repo = repo_top();
    my $rel  = substr($real, length($repo) + 1);
    return 1 if $rel =~ m{^(?:CONTEXT\.md|docs/(?:decisions|roadmap)\.md|docs/adr/[^/]+\.md)$};
    return if $rel !~ m{(?:^|/)CHANGELOG\.md$};
    open(my $git, '-|', 'git', '-C', $repo, 'ls-tree', '--name-only', 'HEAD', '--', $rel) or return;
    my $tracked = <$git>;
    close $git;
    return defined $tracked && $tracked ne '';
}

sub one_file { my $p = args(@_) or return; @$p == 1 && test_file($p->[0]) }
sub needs    { my ($flag, @w) = @_; grep { $_ eq $flag } @w }

my %checks = (
    vitest => sub { (shift // '') eq 'run' && one_file('--reporter=[\w-]+|--silent', @_) },
    jest   => sub { one_file('--runInBand|-i|--ci|--silent|--verbose', @_) },
    pest    => sub { one_file('--compact|--stop-on-failure|--no-coverage|--colors=\w+', @_) },
    phpunit => sub { one_file('--stop-on-failure|--no-coverage|--colors=\w+|--testdox', @_) },
    'artisan test' => sub { one_file('--compact|--stop-on-failure|--no-coverage', @_) },
    'flutter test' => sub { needs('--no-pub', @_) && one_file('--reporter=[\w-]+|--no-pub', @_) },
    'dart test'    => sub { one_file('--reporter=[\w-]+', @_) },
    eslint   => sub { args('--quiet|--max-warnings=\d+|--format=[\w-]+|--no-warn-ignored', @_) },
    tsc      => sub {
        my @w;
        while (defined(my $w = shift)) {
            if ($w =~ /^(?:-p|--project)$/) { defined literal(shift // '') or return }
            else                            { push @w, $w }
        }
        my $p = args('--noEmit|--pretty', @w);
        return $p && !@$p && needs('--noEmit', @w);
    },
    prettier => sub { needs('--check', @_) && args('--check', @_) },
    pint     => sub { needs('--test', @_) && args('--test', @_) },
    phpstan  => sub {
        (shift // '') =~ /^analy[sz]e$/ && args('--no-progress|--memory-limit=\w+|--error-format=\w+|--level=\d', @_);
    },
    'dart analyze'    => sub { args('--fatal-infos|--fatal-warnings|--no-fatal-warnings', @_) },
    'flutter analyze' => sub { args('--fatal-infos|--fatal-warnings|--no-fatal-warnings', @_) },
    'release-it'      => sub { my $p = args('--ci', @_); $p && @$p <= 1 && !grep { !/^(?:patch|minor|major)$/ } @$p },
    map { ("artisan $_" => sub { my $p = args('--[\w-]+(?:=[\w.,:/*@-]*)?|-v{1,3}', @_); $p && !@$p }) } qw(route:list migrate:status about),
);

# Node tools through npx, pnpm (exec), yarn, bunx, bun x or node_modules/.bin;
# PHP tools through vendor/bin; either bare. `npx -y` or `npx x@1` may install.
sub check_allowed {
    my ($cmd, @w) = @_;
    return 1 if join(' ', $cmd, @w) =~ /^(?:pnpm(?: run)?|npm run|yarn(?: run)?|bun run) (?:lint|typecheck)$/;
    my $via = '';
    if ($cmd =~ /^(?:flutter|dart)$/ || $cmd eq 'php' && ($w[0] // '') eq 'artisan' && shift @w) {
        $cmd = ($cmd eq 'php' ? 'artisan' : $cmd) . ' ' . (shift @w // '');
    }
    elsif ($cmd =~ /^(?:npx|bunx|yarn|pnpm|bun)$/) {
        shift @w if $cmd eq 'pnpm' && ($w[0] // '') eq 'exec';
        (shift @w // '') eq 'x' or return if $cmd eq 'bun';
        ($cmd, $via) = (shift @w // return, 'node');
    }
    elsif ($cmd =~ s{^(?:\./)?node_modules/\.bin/}{}) { $via = 'node' }
    elsif ($cmd =~ s{^(?:\./)?vendor/bin/}{})         { $via = 'php' }
    my $check = $checks{$cmd} or return;
    return if $via eq 'node' && !$node{$cmd} || $via eq 'php' && !$php{$cmd};
    return $check->(@w);
}

sub gh_allowed {
    my ($noun, $verb, @rest) = @_;
    my @flat = map { tr/"'\\//dr } @rest;
    return if !defined $verb;
    # a literal tag first; no other repository or target, no file outside the repository
    if ($noun eq 'release' && $verb eq 'create') {
        return if !@rest || !defined literal($rest[0]);
        for (@rest) {
            if (/^-/) { return if !/^--?[A-Za-z][\w-]*$/ || /^(?:-[A-Za-z]*R|--repo|--target)/ }
            else      { my ($t) = literal($_); return if !defined $t || $t =~ m{^/} || !in_repo($t) }
        }
        return 1;
    }
    return !grep { /^--delete/ } @flat if $noun eq 'issue' && $verb =~ /^(?:create|edit|comment)$/;
    return 1 if $noun eq 'issue' && $verb =~ /^(?:close|reopen)$/ || $noun eq 'pr' && $verb eq 'create';
    return sub_issue_add(map { tr/"'\\//dr } $verb, @rest) if $noun eq 'api';
    return $noun eq 'pr' && $verb eq 'merge' && !grep { /^(?:--(?:delete|admin)|-[A-Za-z]*d)/ } @flat;
}

# gh api -X POST repos/<o>/<r>/issues/<n>/sub_issues -F sub_issue_id=<id>, nothing more
sub sub_issue_add {
    my ($method, $path, $id);
    while (defined(my $w = shift)) {
        if    ($w =~ /^(?:-X|--method)$/)         { return if defined $method; $method = shift // return }
        elsif ($w =~ /^(?:-X|--method=)(.+)$/)    { return if defined $method; $method = $1 }
        elsif ($w =~ /^(?:-[fF]|--(?:raw-)?field)$/) {
            return if defined $id || (shift // '') !~ /^sub_issue_id=(\d+)$/;
            $id = $1;
        }
        elsif ($w =~ /^-/ || defined $path) { return }
        else                                { $path = $w }
    }
    return ($method // '') eq 'POST' && defined $id && ($path // '') =~ m{^/?repos/[\w.-]+/[\w.-]+/issues/\d+/sub_issues$};
}

# open -a <browser> <web address or local .html file>
my $browser = qr/^(?:Brave Browser|Google Chrome|Safari|Firefox|Arc|Microsoft Edge|Chromium)$/;
sub open_allowed {
    my @w = @_;
    return if @w != 3 || $w[0] ne '-a' || (expand($w[1]) // '') !~ $browser;
    return if $w[2] !~ /^(?:'([^']*)'|"([^"\\\$`]*)"|([^'"\\\$`]+))$/;
    return unmask($1 // $2 // $3) =~ m{^(?:https?://\S+|file://\S*\.html|[^\s-]\S*\.html)$};
}

# wrangler d1 execute <db> --remote|--local [--json] --command "SELECT ..." with one statement
sub d1_select {
    my ($cmd, @w) = @_;
    (shift @w // '') eq 'exec' or return if $cmd eq 'pnpm';
    $cmd = shift @w // return if $cmd =~ /^(?:npx|bunx|pnpm)$/;
    return if $cmd ne 'wrangler' || join(' ', splice(@w, 0, 2)) ne 'd1 execute' || !defined literal(shift @w // '');
    my ($where, $json, $sql) = (0, 0);
    while (defined(my $w = shift @w)) {
        if    ($w =~ /^--(?:remote|local)$/) { $where++ }
        elsif ($w eq '--json')               { $json++ }
        elsif ($w eq '--command' && !defined $sql) {
            return if (shift @w // '') !~ /^(?:'([^']*)'|"([^"\\\$`]*)")$/;
            $sql = unmask($1 // $2);
        }
        else { return }
    }
    return $where == 1 && $json <= 1 && defined $sql && $sql =~ /^\s*select\b/i && $sql !~ /;\s*\S/;
}

# The one assignment allowed before git; extend by name only when a project proves the need.
my $env_ok = qr{^COMMIT_INTENT=[\w.,:/\@%+-]*$};

my @t = split /(&&|\|\|?|;|(?<![<>])&(?!>)|[()\n])/, $m =~ s/>\|/>/gr;
my ($cond, $chained, @stack) = (0, 0);
my ($out, $carry) = ('', '');
for (my $i = 0; $i < @t; $i += 2) {
    my ($prev, $seg, $next) = ($i ? $t[ $i - 1 ] : '', $t[$i], $t[ $i + 1 ] // '');
    # a newline after an operator continues it
    $prev = $carry if $prev eq "\n" && $t[ $i - 2 ] =~ /^\s*(?:#.*)?$/;
    $carry = $prev;
    if    ($prev eq '&&') { $cond ||= 1 }
    elsif ($prev eq '(') { push @stack, [ $base, $cond, $chained ]; ($cond, $chained) = (0, 0) }
    elsif ($prev eq ')') { ($base, $cond, $chained) = @{ pop @stack // [ undef, 0, 0 ] } }
    else { undef $base if $chained; $chained = 0; $cond = $prev =~ /^[|&]/ ? 2 : 0 }

    my $subst = $next eq '(';
    for ($seg =~ /($q)/g) {
        next if !/^"/ || /^"$cat"$/ && $seg =~ /^\s*(?:gh\s+(?:issue|pr)|git\s+(?:-C\s+\S+\s+)?commit)\s/;
        (my $s = $_) =~ s/\\.//gs;
        $subst = 1 if $s =~ /\$\x04|`|\$\{(?!\w+\})/;
    }
    my ($kept, $bad) = ($seg, $subst || $seg =~ /\x0e/);
    if (!$subst && !$bad && !$complex && !$cond && !@stack && $next !~ /^(?:\||&|\()$/ && $seg =~ /^\s*([A-Za-z_]\w*)=(\S*)\s*$/) {
        my ($name, $word) = ($1, $2);
        local $use_vars = 1;
        # bash sets or fixes these itself, whatever the call assigned
        my $dynamic = $name =~ /^(?:RANDOM|SRANDOM|SECONDS|LINENO|EPOCHSECONDS|EPOCHREALTIME|BASHPID|PPID|PWD|OLDPWD|UID|EUID|SHELLOPTS|BASHOPTS|GROUPS|HISTCMD|BASH_\w+)$/;
        # set once, read only as $NAME or ${NAME}: no read, for, export or ${NAME:=...}
        my $once = (() = $m =~ /(?<![\$\{\w])\Q$name\E(?!\w)/g) == 1 && $m !~ /\$\{\Q$name\E(?!\})/;
        my ($v) = expand($word);
        !$dynamic && $once && defined $v ? ($vars{$name} = $v) : delete $vars{$name};
    }
    if (!$subst) {
        local $use_vars = 1;
        $kept =~ s{($q)|(?:(?<!\S)\d+|&)?(?<!<)(>>?)[ \t]*((?:$q|[^\s"'\\<>&])+)}{
            my ($whole, $op) = ($&, $2 // '');
            my ($f) = defined $1 ? () : expand($3);
            defined $f && $f !~ /[*?]/ && (inside($f) > 1 || $op eq '>>' && lead_doc($f)) ? ' ' : $whole;
        }ge;
    }
    (my $plain = $kept) =~ s{($q)|(?:(?<!\S)\d+|&)?>>?[ \t]*(?:/dev/null|&[\d-]+)(?!\S)|(?<!<)<<-?[ \t]*(?:$q|\w+)|<{1,3}[ \t]*(?:$q|[^\s"'\\<>&])+}{defined $1 ? $1 : ' '}ge;
    (my $bare = $plain) =~ s/$q/\x0f/g;
    $bad ||= $bare =~ /[<>`]|(?:^|\s)#/;
    my ($cmd, @w) = split ' ', $plain;
    ($cmd, @w) = @w if ($cmd // '') eq 'GH_HOST=github.com' && @w && $w[0] eq 'gh';
    if (($cmd // '') eq 'env') {
        my @env = @w;
        splice @env, 0, 2 while @env > 2 && $env[0] eq '-u' && $env[1] =~ /^[A-Za-z_]\w*$/;
        ($cmd, @w) = @env if @env < @w && $env[0] eq 'gh';
    }
    if (($cmd // '') =~ $env_ok) {
        my @env = ($cmd, @w);
        shift @env while @env && $env[0] =~ $env_ok;
        ($cmd, @w) = @env if ($env[0] // '') eq 'git';
    }
    ($cmd //= '') =~ s{^(?:/usr)?/bin/}{};
    # their single-quoted text is data, so a `>` in it is no redirect for the hook
    $kept =~ s/($q)/substr($1, 0, 1) eq "'" ? "''" : $1/ge if $cmd =~ /^(?:printf|echo)$/;

    if ($bare =~ /(?:^|\s)cd(?!\S)|^\s*(?![A-Za-z_]\w*=)\S*[\x0f\$]/) {
        my ($to) = $cmd eq 'cd' && @w == 1 && !$bad ? expand($w[0]) : ();
        if (!defined $to || $to =~ m{[*?]|^-|(?:^|/)\.\.(?:/|$)} || !defined $base && $to !~ m{^/} || $cond == 2 || $next =~ /^(?:\|\|?|&|\()$/ || $complex) {
            undef $base;
        }
        else {
            $base = absolute($to);
            $chained = 1 if $cond || !-d $base;
        }
    }
    elsif (!$subst && !$bad) {
        my $proven =
              $cmd eq 'git' ? git_allowed(@w)
            : $cmd eq 'gh'   ? gh_allowed(@w)
            : $cmd eq 'open' ? open_allowed(@w)
            :                  writes_inside($cmd, @w) || check_allowed($cmd, @w) || d1_select($cmd, @w);
        $kept = '' if $proven;
    }
    if ($kept =~ /^\s*gh\s+api\s/) {
        1 while $kept =~ s/(\s)(?:-X[ \t]*=?|--method(?:=|[ \t]+))(["']?)GET\g{-1}(?=\s|$)/$1/;
    }
    $out .= $kept . $next;
}
(my $flat = $out) =~ s/($q)/substr($1, 0, 1) eq '\\' ? '_' : '""'/ge;
$flat =~ tr/\n/;/;
$flat =~ s/\x0e(\d+)\x0e/$bodies[$1] =~ s{'[^'\x06]*'}{''}gr =~ s{"[^"\x06]*"}{""}gr =~ tr{\x06}{;}r/ge;
$flat =~ s/;[;\s]*;/;/g;
$out =~ s/\x0e(\d+)\x0e/$bodies[$1]/g;
$out =~ s/([;\n])[;\s]*(?=\1)//g;
print unmask($out), "\x1f", unmask($flat);
