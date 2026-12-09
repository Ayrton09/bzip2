#!/bin/sh
# Checks bzgrep, bzdiff and bzmore with awkward file names.
#
#   scripts_test.sh <source dir> <directory with the bzip2 program> <work dir>
#
# Each check prints "ok:" or "FAILED:"; the exit status is 1 if any failed.

src=$1
bindir=$2
work=$3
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

# A pipe is not a regular file, but bzgrep reads it like bzip2 does.
if mkfifo fifo 2>/dev/null; then
	cat a.bz2 > fifo &
	out=`bzgrep hello fifo`
	check "bzgrep reads a named pipe" test "$out" = "hello world"
	wait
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
left=`ls "$work/tmp" | wc -l`
check "bzdiff leaves no temporary file" test "$left" -eq 0
out=`bzdiff a.bz2 "x${esc}[31m${c1}y.bz2" 2>&1`
case "$out" in
	*"$esc"*|*"$c1"*) check "bzdiff shows a missing name without control characters" false ;;
	*)                check "bzdiff shows a missing name without control characters" true ;;
esac

# --- bzmore ---------------------------------------------------------------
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
