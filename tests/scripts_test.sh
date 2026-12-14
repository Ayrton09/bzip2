#!/bin/sh
# Checks bzgrep, bzdiff and bzmore with awkward file names.
#
#   scripts_test.sh <source dir> <directory with the bzip2 program> <work dir>
#
# The test runs in <work dir>/bzip2-scripts-test, which is emptied first;
# nothing else in <work dir> is touched.
#
# Each check prints "ok:" or "FAILED:"; the exit status is 1 if any failed.

# Absolute paths, since the test changes directory (and names may have spaces).
mkdir -p "$3" || exit 1
src=`cd "$1" && pwd` || exit 1
bindir=`cd "$2" && pwd` || exit 1
# Everything goes into a subdirectory of its own, the only thing removed.
work=`cd "$3" && pwd`/bzip2-scripts-test || exit 1
failed=0

check() {
	# check <description> <command...>: the command must succeed
	desc=$1; shift
	if "$@"; then
		printf 'ok:     %s\n' "$desc"
	else
		printf 'FAILED: %s\n' "$desc"
		failed=1
	fi
}

rm -rf "$work"
mkdir -p "$work/bin" "$work/tmp" || exit 1
for s in bzgrep bzdiff bzmore; do
	tr -d '\r' < "$src/$s" > "$work/bin/$s" && chmod +x "$work/bin/$s" || exit 1
done
ln -s bzgrep "$work/bin/bzegrep"
ln -s bzdiff "$work/bin/bzcmp"
# The scripts put /usr/bin first in PATH, so they may run the system bzip2;
# what is checked here is the scripts themselves.
ln -s "$bindir/bzip2" "$work/bin/bzip2"
cd "$work" || exit 1
PATH="$work/bin:$PATH"; export PATH
unset BZIP BZIP2 GREP EGREP FGREP DIFF CMP
TMPDIR="$work/tmp"; export TMPDIR

printf 'hello world\n' > plain.txt
printf 'something else\n' > other.txt
for f in a.bz2 'two words.bz2' '-dash.bz2' '[ab].bz2' 'star*.bz2'; do
	"$bindir/bzip2" -c plain.txt > "./$f" || exit 1
done
"$bindir/bzip2" -c other.txt > b.bz2 || exit 1

# --- bzgrep ---------------------------------------------------------------
out=`bzgrep hello a.bz2`
check "bzgrep finds the text in one file" test "$out" = "hello world"

out=`bzgrep hello a.bz2 b.bz2`
check "bzgrep prefixes the name with several files" test "$out" = "a.bz2:hello world"

bzgrep -q hello a.bz2 b.bz2
check "bzgrep exits 0 when any file matches" test $? -eq 0
bzgrep -q nothing a.bz2 b.bz2
check "bzgrep exits 1 when no file matches" test $? -eq 1
bzgrep -q hello a.bz2 missing.bz2 2>/dev/null
check "bzgrep exits 2 when a file is missing" test $? -eq 2

out=`bzgrep -l hello 'two words.bz2' '[ab].bz2' 'star*.bz2' b.bz2`
expected=`printf '%s\n' 'two words.bz2' '[ab].bz2' 'star*.bz2'`
check "bzgrep -l prints names as they are (no splitting or globbing)" test "$out" = "$expected"

out=`bzgrep hello ./-dash.bz2`
check "bzgrep reads a file whose name starts with a dash" test "$out" = "hello world"

out=`bzgrep --line-number hello a.bz2 b.bz2`
check "bzgrep --line-number is not taken for -l" test "$out" = "a.bz2:1:hello world"

out=`bzegrep 'hel+o' a.bz2`
check "bzegrep uses extended expressions" test "$out" = "hello world"

out=`bzgrep hello -- -dash.bz2`
check "bzgrep takes the names after -- as files" test "$out" = "hello world"
out=`bzgrep -- hello -dash.bz2`
check "bzgrep takes the pattern right after --" test "$out" = "hello world"

# A damaged file is an error (2), not "no match" (1).
head -c 30 a.bz2 > damaged.bz2
bzgrep nothing damaged.bz2 2>/dev/null
check "bzgrep exits 2 on a damaged file" test $? -eq 2
bzgrep nothing damaged.bz2 b.bz2 2>/dev/null
check "bzgrep exits 2 on a damaged file among others" test $? -eq 2
bzgrep -l nothing damaged.bz2 2>/dev/null
check "bzgrep -l exits 2 on a damaged file" test $? -eq 2
bzgrep nothing < damaged.bz2 2>/dev/null
check "bzgrep exits 2 on damaged standard input" test $? -eq 2

out=`bzgrep -e hello -e else a.bz2 b.bz2`
expected=`printf '%s\n' 'a.bz2:hello world' 'b.bz2:something else'`
check "bzgrep keeps every -e pattern" test "$out" = "$expected"
printf 'nothing\nelse\n' > 'pattern file'
out=`bzgrep -f 'pattern file' -e hello a.bz2 b.bz2`
check "bzgrep takes -f with a name with spaces and -e together" test "$out" = "$expected"
out=`bzgrep 'o w' a.bz2`
check "bzgrep keeps spaces in the pattern" test "$out" = "hello world"
bzgrep -q -- -hello a.bz2
check "bzgrep -- -pattern searches for the dash too" test $? -eq 1
printf -- '-hello\n' | "$bindir/bzip2" -c > dashtext.bz2
out=`bzgrep -- -hello dashtext.bz2`
check "bzgrep -- -pattern finds it" test "$out" = "-hello"
out=`bzgrep -e -hello dashtext.bz2`
check "bzgrep -e -pattern finds it" test "$out" = "-hello"
out=`bzgrep "it's" a.bz2; echo $?`
check "bzgrep takes a quote in the pattern" test "$out" = "1"
out=`bzgrep 'hel+o' a.bz2; echo $?`
check "bzgrep -e keeps basic expressions (+ is literal)" test "$out" = "1"

printf 'Hello there\nsomething else\n' | "$bindir/bzip2" -c > mixed.bz2
out=`bzgrep -ie hello mixed.bz2`
check "bzgrep -ie PATTERN (cluster ending in e)" test "$out" = "Hello there"
printf 'hello\n' > pf
out=`bzgrep -nf pf a.bz2`
check "bzgrep -nf FILE (cluster ending in f)" test "$out" = "1:hello world"
out=`bzgrep -ihello mixed.bz2; echo $?`
check "bzgrep -ihello is -i -h -e llo... as grep reads it" test "$out" = "`printf 'Hello there\nsomething else\n' | grep -ihello; echo $?`"
out=`bzgrep -vfpf a.bz2 mixed.bz2`
check "bzgrep -vfFILE (value attached to the cluster)" test "$out" = "`printf '%s\n' 'mixed.bz2:Hello there' 'mixed.bz2:something else'`"
out=`bzgrep hello - < a.bz2`
check "bzgrep reads - as the standard input" test "$out" = "hello world"
out=`bzgrep hello a.bz2 - < a.bz2`
check "bzgrep names - (standard input) among files" test "$out" = "`printf '%s\n' 'a.bz2:hello world' '(standard input):hello world'`"

pat=`printf 'other\n\n.'`
pat=${pat%.}
out=`bzgrep -e "$pat" a.bz2; echo $?`
check "bzgrep keeps trailing newlines of a pattern (empty pattern matches)" test "$out" = "`printf 'hello world\n0'`"
out=`bzgrep -H hello a.bz2`
check "bzgrep -H shows the real file name" test "$out" = "a.bz2:hello world"
out=`bzgrep --with-filename hello a.bz2`
check "bzgrep --with-filename shows the real file name" test "$out" = "a.bz2:hello world"
out=`bzgrep -L hello a.bz2 b.bz2`
check "bzgrep -L lists the real names of files without a match" test "$out" = "b.bz2"
out=`bzgrep --files-without-match hello a.bz2 b.bz2`
check "bzgrep --files-without-match lists the real names" test "$out" = "b.bz2"
out=`bzgrep -Hc hello a.bz2`
check "bzgrep -Hc prefixes the count with the name" test "$out" = "a.bz2:1"
out=`bzgrep -Hh hello a.bz2 b.bz2`
check "bzgrep -Hh: the last of -H/-h wins" test "$out" = "hello world"

out=`printf 'hello\n' | bzgrep -f - a.bz2`
check "bzgrep -f - reads the patterns from the standard input" test "$out" = "hello world"
out=`printf 'else\n' | bzgrep -f - -e hello a.bz2 b.bz2`
check "bzgrep -f - with -e and several files" test "$out" = "`printf '%s\n' 'a.bz2:hello world' 'b.bz2:something else'`"
out=`bzgrep -ql hello a.bz2; echo $?`
check "bzgrep -ql prints nothing" test "$out" = "0"
out=`bzgrep -lZ hello a.bz2 b.bz2 | tr '\000' '@'`
check "bzgrep -lZ ends names with NUL" test "$out" = "a.bz2@"
out=`bzgrep -LZ hello a.bz2 b.bz2 | tr '\000' '@'`
check "bzgrep -LZ ends names with NUL" test "$out" = "b.bz2@"
out=`bzgrep -HZ hello a.bz2 | tr '\000' '@'`
check "bzgrep -HZ puts NUL after the name" test "$out" = "a.bz2@hello world"
printf 'one\ntwo\nhello\nfour\n' | "$bindir/bzip2" -c > ctx.bz2
# A damaged file is not "without match": -L does not list it.
out=`bzgrep -L hello damaged.bz2 2>/dev/null; echo $?`
check "bzgrep -L does not list a damaged file" test "$out" = "2"
out=`bzgrep -H --label=custom hello < a.bz2`
check "bzgrep --label=NAME names the standard input" test "$out" = "custom:hello world"
out=`bzgrep -H --label custom hello < a.bz2`
check "bzgrep --label NAME names the standard input" test "$out" = "custom:hello world"
out=`bzgrep -HnA1 hello ctx.bz2`
check "bzgrep -HnA1 uses '-' on context lines" test "$out" = "`printf '%s\n' 'ctx.bz2:3:hello' 'ctx.bz2-4-four'`"

# A grep without --label (busybox): the script prints the names itself.
cat > "$work/bin/nolabel-grep" <<'EOF'
#!/bin/sh
for a do
	case "$a" in --label*) echo "grep: unrecognized option '$a'" >&2; exit 2;; esac
done
exec grep "$@"
EOF
chmod +x "$work/bin/nolabel-grep"
out=`GREP=nolabel-grep bzgrep -c hello a.bz2 2>&1; echo $?`
check "the grep without --label runs" test "$out" = "`printf '1\n0'`"
out=`GREP=nolabel-grep bzgrep -L hello damaged.bz2 2>/dev/null; echo $?`
check "bzgrep -L without --label does not list a damaged file" test "$out" = "2"
out=`GREP=nolabel-grep bzgrep -L nothing a.bz2 2>/dev/null; echo $?`
check "bzgrep -L without --label lists a good file without a match" test "$out" = "`printf 'a.bz2\n1'`"
out=`GREP=nolabel-grep bzgrep -l hello a.bz2 b.bz2`
check "bzgrep -l without --label" test "$out" = "a.bz2"
out=`GREP=nolabel-grep bzgrep -L hello a.bz2 b.bz2`
check "bzgrep -L without --label" test "$out" = "b.bz2"
out=`GREP=nolabel-grep bzgrep -lZ hello a.bz2 b.bz2 | tr '\000' '@'`
check "bzgrep -lZ without --label" test "$out" = "a.bz2@"
out=`GREP=nolabel-grep bzgrep -ql hello a.bz2`
check "bzgrep -ql without --label prints nothing" test -z "$out"
out=`GREP=nolabel-grep bzgrep -H hello a.bz2`
check "bzgrep -H without --label" test "$out" = "a.bz2:hello world"
out=`GREP=nolabel-grep bzgrep -HZ hello a.bz2 | tr '\000' '@'`
check "bzgrep -HZ without --label" test "$out" = "a.bz2@hello world"
out=`GREP=nolabel-grep bzgrep hello a.bz2 b.bz2`
check "bzgrep with several files without --label" test "$out" = "a.bz2:hello world"

# grep stops reading after the first match with -q and -l: bzip2 then dies
# of SIGPIPE, which is not an error.
# A few MB of text, far more than a pipe holds.
awk 'BEGIN { for (i = 0; i < 400000; i++) print "line " i }' > big.txt
cat plain.txt big.txt | "$bindir/bzip2" -c > bigmatch.bz2
bzgrep -q hello bigmatch.bz2
check "bzgrep -q exits 0 when grep stops early" test $? -eq 0
# -m 0: grep reads nothing and bzip2 dies of SIGPIPE; still "no match".
# (Only where grep -m 0 means that, as in GNU grep; macOS grep prints all.)
if test -z "`printf 'hello\n' | grep -m 0 hello`"; then m0=1; else m0=0; fi
if test $m0 -eq 1; then
	bzgrep -m 0 hello bigmatch.bz2 >/dev/null
	check "bzgrep -m 0 on a big file exits 1" test $? -eq 1
fi
out=`bzgrep -l hello bigmatch.bz2 b.bz2; echo $?`
expected=`printf '%s\n' bigmatch.bz2 0`
check "bzgrep -l exits 0 when grep stops early" test "$out" = "$expected"

# With SIGPIPE ignored, bzip2 exits 1 (broken pipe) when grep stops early.
(
	trap '' PIPE
	if test $m0 -eq 1; then
		bzgrep -m 0 hello bigmatch.bz2 >/dev/null 2>&1
		check "SIGPIPE ignored: bzgrep -m 0 on a big file exits 1" test $? -eq 1
		bzgrep -m 0 hello < bigmatch.bz2 >/dev/null 2>&1
		check "SIGPIPE ignored: bzgrep -m 0 on big standard input exits 1" test $? -eq 1
	fi
	bzgrep -q hello < bigmatch.bz2 2>/dev/null
	check "SIGPIPE ignored: bzgrep -q on big standard input exits 0" test $? -eq 0
	BZIP2=--invalid bzgrep -q hello < bigmatch.bz2 2>/dev/null
	check "SIGPIPE ignored: bzip2 failing on standard input exits 2" test $? -eq 2
	if test $m0 -eq 1; then
		BZIP2=-d bzgrep -m 0 hello < bigmatch.bz2 >/dev/null 2>&1
		check "SIGPIPE ignored: a valid \$BZIP2 (-d), -m 0 on standard input exits 1" test $? -eq 1
	fi
	BZIP2=--decompress bzgrep -q hello < bigmatch.bz2 2>/dev/null
	check "SIGPIPE ignored: a valid \$BZIP2 (--decompress), -q on standard input exits 0" test $? -eq 0
	bzcmp -n 3 bigmatch.bz2 bigmatch.bz2 >/dev/null 2>&1
	check "SIGPIPE ignored: bzcmp -n 3 on big files exits 0" test $? -eq 0
	exit $failed
) || failed=1

# A directory given by name is an error even when NAME.bz2 exists.
mkdir notes
"$bindir/bzip2" -c plain.txt > notes.bz2
bzgrep -q hello notes 2>/dev/null
check "bzgrep: a directory NAME is not replaced by NAME.bz2" test $? -eq 2
# A broken symbolic link NAME is not replaced by NAME.bz2 either.
if ln -s does-not-exist link 2>/dev/null && test -h link; then
	"$bindir/bzip2" -c plain.txt > link.bz2
	bzgrep -q hello link 2>/dev/null
	check "bzgrep: a broken link NAME is not replaced by NAME.bz2" test $? -eq 2
fi
"$bindir/bzip2" -c plain.txt > only.bz2
out=`bzgrep hello only`
check "bzgrep: NAME.bz2 is used when NAME does not exist" test "$out" = "hello world"

# bzip2 failing for another reason (here a bad option in $BZIP2) is an error,
# not grep or cmp stopping early.
out=`BZIP2=--invalid bzgrep -L hello a.bz2 2>/dev/null; echo $?`
check "bzgrep -L: bzip2 failing (bad \$BZIP2) lists nothing, exits 2" test "$out" = "2"
BZIP2=--invalid bzgrep hello a.bz2 >/dev/null 2>&1
check "bzgrep: bzip2 failing (bad \$BZIP2) exits 2" test $? -eq 2
BZIP2=--invalid bzgrep -q hello < a.bz2 >/dev/null 2>&1
check "bzgrep on standard input: bzip2 failing exits 2" test $? -eq 2

mkdir folder
out=`bzgrep -L hello folder 2>/dev/null; echo $?`
check "bzgrep: a directory is an error, not listed" test "$out" = "2"
bzgrep -q hello folder a.bz2 2>/dev/null
check "bzgrep: a directory among files still exits 2" test $? -eq 2

# A pipe is not a regular file, but bzgrep reads it like bzip2 does.
# (Not with Git Bash/MSYS2: a native Windows bzip2 cannot open their pipes.)
case `uname -s 2>/dev/null` in
	MINGW* | MSYS*) fifo_ok=0 ;;
	*)              fifo_ok=1 ;;
esac
if test $fifo_ok -eq 1 && mkfifo fifo 2>/dev/null && test -p fifo; then
	cat a.bz2 > fifo &
	out=`bzgrep hello fifo`
	check "bzgrep reads a named pipe" test "$out" = "hello world"
	wait
	# With SIGPIPE ignored and grep stopping early, a pipe must not be read
	# a second time (that would wait for a writer forever).
	if command -v timeout >/dev/null 2>&1; then
		rm -f fifo2 && mkfifo fifo2
		(
			trap '' PIPE
			cat bigmatch.bz2 > fifo2 2>/dev/null &
			timeout 30 bzgrep -q hello fifo2
			r=$?
			wait
			exit $r
		)
		check "SIGPIPE ignored: bzgrep -q on a big named pipe exits 0 (no hang)" test $? -eq 0
	fi
fi

esc=`printf '\033'`
c1=`printf '\302\233'`
out=`bzgrep hello "x${esc}[31m${c1}y.bz2" 2>&1`
case "$out" in
	*"$esc"*|*"$c1"*) check "bzgrep shows a missing name without control characters" false ;;
	*)                check "bzgrep shows a missing name without control characters" true ;;
esac

# --- bzdiff / bzcmp -------------------------------------------------------
bzcmp a.bz2 'two words.bz2'
check "bzcmp compares names with spaces (same content)" test $? -eq 0
bzcmp a.bz2 b.bz2 >/dev/null
check "bzcmp reports different content" test $? -eq 1
out=`bzdiff '[ab].bz2' 'two words.bz2' 2>&1`
check "bzdiff does not expand a name with [ ] as a pattern" test $? -eq 0 -a -z "$out"
bzdiff -- -dash.bz2 a.bz2 >/dev/null 2>&1
check "bzdiff accepts -- before a name that starts with a dash" test $? -eq 0
: > empty.txt
bzdiff -U 1 a.bz2 plain.txt >/dev/null 2>&1
check "bzdiff -U 1 takes 1 as the value of -U" test $? -eq 0
out=`bzdiff -U 1 a.bz2 other.txt | grep -c '^@@'`
check "bzdiff -U 1 shows a unified diff" test "$out" = "1"
bzdiff -wU 1 a.bz2 plain.txt >/dev/null 2>&1
check "bzdiff -wU 1 (value letter at the end of a cluster)" test $? -eq 0
out=`bzdiff --label 'first name' -u a.bz2 other.txt | sed -n 1p`
check "bzdiff --label with a space in its value" test "$out" = "--- first name"
bzcmp -n 3 a.bz2 'two words.bz2'
check "bzcmp -n 3 takes 3 as the value of -n" test $? -eq 0
BZIP2=--invalid bzdiff a.bz2 empty.txt >/dev/null 2>&1
check "bzdiff: bzip2 failing (bad \$BZIP2) is trouble, not equal" test $? -eq 2
BZIP2=--invalid bzdiff a.bz2 plain.txt >/dev/null 2>&1
check "bzdiff: bzip2 failing (bad \$BZIP2) is trouble, not different" test $? -eq 2
bzdiff damaged.bz2 empty.txt >/dev/null 2>&1
check "bzdiff exits 2 when the file is damaged (not equal)" test $? -eq 2
bzdiff empty.txt damaged.bz2 >/dev/null 2>&1
check "bzdiff exits 2 when the second file is damaged" test $? -eq 2
"$bindir/bzip2" -c empty.txt > empty.bz2
bzdiff damaged.bz2 empty.bz2 >/dev/null 2>&1
check "bzdiff exits 2 when one of two .bz2 files is damaged" test $? -eq 2
bzdiff empty.bz2 damaged.bz2 >/dev/null 2>&1
check "bzdiff exits 2 when the other .bz2 file is damaged" test $? -eq 2
: > damaged
bzdiff damaged.bz2 >/dev/null 2>&1
check "bzdiff with one name exits 2 when it is damaged" test $? -eq 2
"$bindir/bzip2" -c big.txt > big2.bz2
cat plain.txt big.txt | "$bindir/bzip2" -c > big3.bz2
bzcmp big2.bz2 big3.bz2 >/dev/null 2>&1
check "bzcmp exits 1 when cmp stops early at a difference" test $? -eq 1
bzcmp -n 3 big2.bz2 big2.bz2 >/dev/null 2>&1
check "bzcmp -n 3 on big files exits 0 (cmp stops reading early)" test $? -eq 0
bzdiff plain.txt >/dev/null 2>&1
check "bzdiff with one name exits 2 when the .bz2 is missing" test $? -eq 2
bzdiff a.bz2 missing.txt >/dev/null 2>&1
check "bzdiff exits 2 when a file is missing" test $? -eq 2
if test "`id -u 2>/dev/null`" != 0; then
	cp damaged.bz2 unreadable.bz2 && chmod 000 unreadable.bz2
	bzdiff unreadable.bz2 other.txt >/dev/null 2>&1
	check "bzdiff exits 2 on a file it cannot read" test $? -eq 2
	chmod 644 unreadable.bz2
fi
left=`ls "$work/tmp" | wc -l`
check "bzdiff leaves no temporary file" test "$left" -eq 0
out=`bzdiff a.bz2 "x${esc}[31m${c1}y.bz2" 2>&1`
case "$out" in
	*"$esc"*|*"$c1"*) check "bzdiff shows a missing name without control characters" false ;;
	*)                check "bzdiff shows a missing name without control characters" true ;;
esac

# --- bzmore ---------------------------------------------------------------
if ! command -v more >/dev/null 2>&1; then
	printf 'skipped: bzmore checks (no "more" program)\n'
	exit $failed
fi
"$bindir/bzip2" -c plain.txt > "e${esc}[31m${c1}x.bz2"
out=`LC_ALL=C bzmore "e${esc}[31m${c1}x.bz2" a.bz2 2>&1 < /dev/null | cat`
case "$out" in
	*"$esc"*|*"$c1"*) check "bzmore shows no control character from a file name (C locale)" false ;;
	*)                check "bzmore shows no control character from a file name (C locale)" true ;;
esac
case "$out" in
	*"hello world"*) check "bzmore prints the contents" true ;;
	*)               check "bzmore prints the contents" false ;;
esac

exit $failed
