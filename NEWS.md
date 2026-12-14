# Bzip2 News

## 1.1.0-p2 (14 December 2026)

Revision 2 of 1.1.0-p1: fixes for the `bzgrep` and `bzdiff` scripts, Meson
on Windows and CMake install paths. The library and the programs are the
same as in 1.1.0-p1, and still report 1.1.0.

### Fixes

* `bzdiff` / `bzcmp` reported a damaged `.bz2` file as equal (exit 0) to
  what it decompressed to before the damage, for example an empty file: the
  exit status of `bzip2` was lost in the pipe. A file that cannot be
  decompressed now gives 2 ("trouble"), as `cmp` and `diff` do; so do a
  missing file and a usage error, which gave 1 ("different").
* `bzgrep` reported a damaged file as "no match" (exit 1) instead of an
  error (2), for the same reason, also with `-l` and on standard input.
* `bzgrep -e A -e B` used only the last pattern and then took the earlier
  one as a file name; every `-e` and `-f` is now passed on, also with spaces
  in patterns or pattern file names. Patterns are always given to `grep`
  after `-e`, so `bzgrep -- -x` searches for `-x` (it searched for `x`).
  `bzgrep -e` no longer switches to extended expressions (a workaround for
  old SVR4 `grep` that changed what the pattern meant).
* `bzgrep` reads `-` as the standard input, as `grep` does (it reported
  "No such file"), and `-f -` reads the patterns from it (they were lost:
  `grep` read the decompressed data instead).
* `bzgrep` shows real file names with `-H`, `-L`, `-l` and `-Z`. Before
  lines, with a `grep` that has `--label` (GNU and BSD), the name is given
  to `grep`, which prints it as for a plain file (NUL with `-Z`, `-` before
  context lines); other `grep`s (busybox) get "name:" or "name" and NUL from
  the script. `-l` and `-L` are done by the script, so `-L` never lists a
  damaged file that `grep` could only read in part. Before, `-H` and `-L`
  showed "(standard input)", `-lZ` ended names with a newline and `-ql`
  printed the name. `--label` names the standard input, as in `grep`.
* `bzgrep -m 0`, and `bzcmp -n N` on large files, no longer report an error:
  `grep` or `cmp` stopping early is not a decompression failure. Only that
  is let through: `bzip2` killed by SIGPIPE, or exiting with 1 (a broken
  pipe when SIGPIPE is ignored) on a regular file that then decompresses
  fine, or on a pipe or the standard input when `bzip2` itself works with
  the options in `$BZIP2`. Any other failure of `bzip2` (a bad option in
  `$BZIP2`, for one) is an error (2).
* `bzgrep` reports a directory as an error (2) instead of searching it as
  an empty file (`-L` listed it), and only tries `NAME.bz2` when `NAME`
  does not exist at all (not even as a broken symbolic link).
* `bzdiff` passes the value of an option that takes one (`diff -U 1`,
  `--label NAME`, `cmp -n 10`) instead of taking it for a file name, and
  values with spaces are kept. It reports a file it cannot read as trouble
  (2), and so does `bzdiff FILE` when `FILE.bz2` does not exist (it gave 1,
  "different").
* `install_links.py` (Meson's install script) is checked out with LF, so it
  runs from a Windows checkout used in WSL or Cygwin.
* `bzgrep` and `bzdiff` now get the exit status of `bzip2` through a file in
  a private temporary directory (`mktemp -d`, under `$TMPDIR`), which works
  in every POSIX shell, including ksh93. `$GREP`, `$EGREP` and `$FGREP` are
  run through `eval`, so quotes in them are honoured.
* Meson on Windows: `bunzip2` and `bzcat` are copies of `bzip2.exe`; the
  install script looked for `bzip2` and failed.
* CMake: with an absolute `CMAKE_INSTALL_INCLUDEDIR`, `find_package(BZip2)`
  failed because the package config put the install prefix in front of it.
  `bzip2.pc` lost everything after a space in a directory (`include files`),
  and installing failed on Windows with a directory written with
  backslashes. Spaces in the prefix and the directories are now written as
  `\ ` in `bzip2.pc`, which `pkg-config` and `pkgconf` read as part of the
  path. CI installs these layouts and checks the package and `bzip2.pc`
  (`tests/install_layouts.cmake`).

## 1.1.0-p1 (9 December 2026)

The first release of this repository: bzip2 1.1.0 development code with
patches, revision 1 (`-p1`). The programs and `BZ2_bzlibVersion()` report
1.1.0. Upstream has not released a 1.1.0 of its own.

Upstream's `master` (gitlab.com/bzip2/bzip2, last changed in May 2023) merged
onto the cpp-pm/bzip2 packaging, plus the later fixes from the 1.0.x line at
sourceware.org, with these changes on top.

### Security and correctness fixes from sourceware.org (1.0.x, 2022-2026)

Upstream `master` does not have these; they come from
`https://sourceware.org/git/bzip2.git` (commit ids in brackets).

* CVE-2026-42250: `bzip2recover` wrote one element past its block tables on
  input with 50000 or more block headers (an off-by-one in the limit check)
  [35d122a].
* `bzip2recover`: one more wraparound check on block boundaries [6ab7670];
  `errno` cleared before `getc()`, so a normal end of file is not reported as
  a read error [4d3533d]; the block being written is flushed and closed on an
  early end of file [9515e7f]; the output name is built with `snprintf()`
  [af35561]; no crash when started with an empty `argv` [f153ef2].
* `bzip2`: no crash when started with an empty `argv` [af79253]; `isspace()`
  called with `unsigned char` [fbc4b11].
* `BZ2_bzWriteClose64()` / `BZ2_bzclose()` leaked the whole compressor state
  (about 7.5 MB) after a write error [7bfa6b4].
* The compressor initialises all of its `fave`/`cost` tables (no change to the
  output) [9de658d].
* `bzlib.h` includes `<stdio.h>` outside `extern "C"` [2b76d78].

### Other fixes

* File names with control characters reached the terminal as they were, so
  a crafted name could send escape sequences to it from an error message of
  `bzip2` or `bzip2recover` (sourceware bug 33276, still open upstream).
  Names are now shown with `?` for control characters; the files themselves
  are opened by their real names. `bzgrep`, `bzdiff` and `bzmore` do the
  same in their messages.
* `bzgrep`, `bzdiff` and `bzmore`: file names are passed after `--`, so a
  name that starts with `-` is not taken as an option of `bzip2`, `diff` or
  `cmp`; names are printed with `printf` instead of `echo` (no word
  splitting, globbing or backslash escapes); `bzdiff` no longer splits or
  globs names with spaces or `[`/`*` (it compared other files than the ones
  given), accepts `--`, and removes its temporary file when interrupted.
  `bzgrep` exits like `grep`: 0 if any file matched (it returned 1 when the
  last file did not match), 1 if none did, 2 on a missing file; `-C` and `-m`
  take their argument, `--` ends the options, and long options such as
  `--line-number` no longer turn on `-l`. `bzmore` only stops between files when the output is a
  terminal (`test -t` had no file descriptor).
* `BZ2_bzopen()` crashed on Windows: upstream adds the `"e"` (close-on-exec)
  letter to the `fopen()` mode, which the Microsoft C library rejects by
  aborting the program. Windows now uses `"N"` (not inherited by child
  processes), the equivalent there.
* `bzip2recover` on Windows overwrote existing files, and failed with paths
  that use `/`. It now refuses to overwrite, as on Unix, and accepts `\`, `/`
  and drive letters.
* `bzip2` on Windows now also creates its output file exclusively, so a file
  that appears between the existence check and the open is never replaced.
* `bzip2recover` leaked its input stream (also fixed on sourceware, 42cc1a9),
  and printed 64-bit counters with `%Lu`, which is not valid C for an integer
  (glibc happens to accept it); it now uses `%llu` (as sourceware 33866ef;
  `%I64u` with MSVC).
* The SIGSEGV/SIGBUS handler writes with a loop over `write()` and checks its
  result, so it builds with glibc's `warn_unused_result` and `-Werror`.
* `bzlib.c`, `bzip2.c` and `bzip2recover.c` ask for the POSIX declarations they
  use, so that a strict `-std=c89`/`-std=c99` build no longer treats
  `fdopen()` as an implicit `int` function (which truncates the `FILE*` on
  64-bit systems). The normal CMake and Meson builds were not affected.
* `bzlib.h` no longer includes `<windows.h>` (upstream's own unmerged fix):
  every program that included `bzlib.h` got thousands of Windows macros. The
  calling convention stays `__stdcall` on 32-bit Windows, as in the official
  `libbz2.dll`.
* Version strings that were still 1.0.6 or 2010 in upstream's code
  (`bzip2recover`, `--license`, source headers, `COPYING`, the Windows version
  resource) are corrected; the program versions now come from the build.
* Upstream's `libbz2.def` named the DLL `bz2-1`, while CMake builds `bz2.dll`.
  The `LIBRARY` line is gone (MinGW's linker also rejects one without a
  name), so each linker names the DLL after its output: `bz2.dll` with MSVC,
  `libbz2.dll` with MinGW. On 32-bit MinGW the undecorated `__stdcall` names
  are exported, as in the official DLL.
* Copies and sizes that could not overflow but whose bounds were implicit
  are now explicit, as reported by CodeQL: `default_bzalloc` multiplies in
  `size_t`, names are copied with their known length, and `bzip2recover`
  builds each output name with one bounded `snprintf` (same names as before).
  The `BZ_NO_STDIO` definition of `NULL` is now inside the include guard of
  `bzlib_private.h`.
* The messages about internal errors and crashes point to this repository's
  issues instead of upstream's. `bzip2recover` names the output file, not the
  input, when writing fails (it said "error reading").
* `isdigit()` was called with a possibly negative `char` in `BZ2_bzopen()`.
* Upstream's test harness never detected valgrind errors (its log check could
  not match), and checked `is_dir` without calling it, so a missing input
  directory went unnoticed.

### Visible changes compared to bzip2 1.0.8

Compressed output is byte-for-byte the same as bzip2 1.0.8's, and damaged
input is accepted or refused in the same way (checked against the official
1.0.8 release on thousands of inputs). What a user of 1.0.8 can notice:

* The version is 1.1.0: `BZ2_bzlibVersion()` returns `"1.1.0"` (1.0.8
  returned `"1.0.8, 13-Jul-2019"`), and the programs print it in their help
  and messages.
* `-V`/`--version` and `-L`/`--license` print to stdout and exit with 0;
  1.0.8 printed to stderr and then went on to compress or decompress stdin
  (upstream change).
* `bzip2recover` does not overwrite existing `recNNNNN*.bz2` files (it stops
  with exit 1) and creates them for the owner only (mode 0600) instead of
  following the umask (upstream and sourceware change).
* File names with control characters are shown with `?` in messages.
* On Linux the shared library is `libbz2.so.1` (see `USE_OLD_SONAME`), and it
  exports only the public API.
* `bzgrep` exits like `grep` (see above).

### For cpp-pm/Hunter users

* The DLL is now `bz2.dll` with MSVC and `libbz2.dll` with MinGW (cpp-pm
  named it `bz2-1-vc<version>-mt-<arch>.dll`).
* On 32-bit Windows the functions are `__stdcall`, as in the official
  `libbz2.dll`; cpp-pm's header used the compiler's default (`__cdecl`).
  Rebuild against this header rather than mixing binaries. 64-bit Windows has
  a single calling convention and is not affected.
* `find_package(BZip2 CONFIG)` and `BZip2::bz2` work as before.

### Build

* CMake 3.22 to 4.x (cpp-pm required 3.0, which CMake 4 refuses).
* CMake installs a package: `find_package(BZip2 CONFIG)` gives `BZip2::BZip2`
  (the name of CMake's own module), `BZip2::bz2` (cpp-pm/Hunter) and
  `BZip2::bz2_static`, plus the `BZIP2_*` variables; the same names work with
  `add_subdirectory()`/`FetchContent`.
* `BUILD_SHARED_LIBS` picks shared or static. The static library is
  `libbz2.a`, except with MSVC, where `bz2.lib` is the DLL's import library and
  the static one is `bz2_static.lib`.
* `bunzip2` is installed (upstream installed it as `bunzip`).
* With MSVC, `bzip2.exe` and `bzip2recover.exe` use the static C runtime, so
  they run without the Visual C++ redistributable; `bz2.dll` and the static
  library keep the usual DLL runtime, which their users share (the API passes
  `FILE*` between them).
* Release workflow: Windows x64, x86 and ARM64 zips built and tested by
  GitHub Actions, with SHA256SUMS and a build provenance attestation.
* `USE_OLD_SONAME=ON` builds again (both libraries generated `libbz2.so`) and
  installs `libbz2.so.1.0` next to `libbz2.so.1`.
* The shared library exports only the public `BZ2_bz*` API: with GCC and
  Clang through symbol visibility, as the Meson build already did, and on
  Windows through `libbz2.def`; the internal `BZ2_*` helpers are hidden.
* Used with `add_subdirectory()`/`FetchContent`, bzip2 no longer adds itself
  to the parent's install (`BZIP2_INSTALL`, on only at top level), and it
  reads its feature options from `BZIP2_ENABLE_TESTS` and so on, so the
  parent's own `ENABLE_TESTS`/`ENABLE_DEBUG` options do not change it.
* `ENABLE_DOCS` builds and installs the HTML manual (it never built anything:
  the commands had no target and passed the wrong file to `xmlproc.sh`). The
  PDF and PostScript manuals needed PassiveTeX, which current distributions
  no longer ship.
* Man pages are installed only with the programs; the `dlltest` example is
  built with `ENABLE_EXAMPLES` but not installed, and no longer fails with
  `ENABLE_WERROR`.
* The programs are exported as `BZip2::bzip2_bin` and `BZip2::bzip2recover`,
  as in the cpp-pm/Hunter package.
* Meson installs `bzip2.pc`, the same name as CMake and the distributions
  (it was `bz2.pc`), and the `bzcat.1` man page (it was named `bzcat`).
* Man pages, documentation and `bzip2.pc` follow the install prefix, also when
  it is chosen at install time with `cmake --install --prefix` (upstream wrote
  the man pages and documentation to the configure-time prefix, and
  `bzip2.pc` held absolute configure-time paths; it is now written at install
  time).
* `_FILE_OFFSET_BITS=64` on Unix, as the original Makefile had, for files over
  2 GB on 32-bit systems.
* The default warnings are a set the code is clean with, so most CI builds use
  `-Werror`/`/WX`; upstream's full list is `ENABLE_EXTRA_WARNINGS`.
* Python is optional; without it the C and CMake tests still run.
* Removed files that no longer built: from cpp-pm `makefile.vc`, the old
  release scripts and `libbz2.rc`; from upstream a stale `version.rc` (the
  build uses `version.rc.in`) and its GitLab CI and AppVeyor files.

### Tests and CI

* New tests: the library API in C (every block size, one-byte streaming,
  damaged and truncated input, bad parameters, the stdio interface), exact
  output against the reference files at levels 1 to 3, and the programs'
  behaviour (exit codes, `--version`, `-t`/`-qt` on damaged files, no
  overwriting, recovery into a subdirectory, the CVE-2026-42250 block limit,
  control characters in names), and the scripts (`bzgrep`, `bzdiff`,
  `bzmore`) with names that have spaces, wildcards or a leading `-`. The tests
  can run in parallel (`ctest -j`).
* GitHub Actions: MSVC x64/x86/ARM64, MinGW, Linux GCC/Clang/ARM64, strict
  C99, ASan+UBSan (with upstream's large test suite), valgrind, Meson, macOS,
  and the oldest supported CMake. The MSVC, Linux and macOS jobs also install
  the package and build a program against it. CodeQL and Dependabot are set
  up.

## 1.1.0 (unreleased)

### General Announcements

[Micah Snyder](https://gitlab.com/micahsnyder) is the new maintainer of Bzip2
for feature development (v1.1+).

The Bzip2 feature development project is hosted on GitLab and can be found at
https://gitlab.com/bzip2/bzip2

Bzip2 version 1.0 is being maintained by Mark Wielaard at Sourceware and can be
found at https://sourceware.org/git/?p=bzip2.git

### Changes

Build system changes:

* Instead of the historical Makefile, Bzip2 now comes with two supported build
  systems (Meson and CMake).
  Either of the supported ones should build a shared library as per modern
  practices. Please see the file [COMPILING.md](COMPILING.md) for details.

Important note when compiling for Linux:

* The SONAME for libbz2 for version 1.0 was: `libbz2.so.1.0`
  Some distros patched it to `libbz2.so.1` to be supported by libtool.
  Others did not.

  We had to make a choice when switching from Makefiles -> CMake + Meson.
  So, the SONAME for libbz2 for version 1.1 is now: `libbz2.so.1`

  Distros that need it to be ABI compatible with the old SONAME may either:

  1. Use CMake for the build with the option `-D USE_OLD_SONAME=ON`.
     This will build an extra copy of the library with the old SONAME.

  2. Use `patchelf --set-soname` after the build to change the SONAME and
    install an extra symlink manually: `libbz2.so.1.0 -> libbz2.so.1.0.9`

  You can check the SONAME with: `objdump -p libbz2.so.1.0.9 | grep SONAME`

Other changes, fixes:

* Use `O_CLOEXEC` for `bzopen()`. (Federico Mena Quintero)

* Fix `mingw` compilation. (Marty E. Plummer, Dylan Baker)

* Fix Visual Studio compilation. (Phil Ross)

* Don't let `bzip2recover` overwrite existing output files by default.
  (Colin Phipps)

### Special Thanks

* Julian Seward for ceding maintainership and providing lots of advice
  and interesting anecdotes.

* Mark Wielaard for constructing a repository based on tarballs from
  the original releases. For a different construction by Evan Nemerson, see
  https://gitlab.com/bzip2/bzip2/issues/7

* Federico Mena Quintero for his maintainership of the project June 2019 -
  June 2021. Federico picked up the project from Julian Seward. He coordinated
  and contributed to a patching and modernization effort, completed in this
  release.

* Erich Córdoba and Jordan Petridis for the Continuous Integration
  infrastructure.

* Phil Ross for the Windows build fixes.

* Dylan Baker for the Meson infrastructure.

* Micah Snyder for the CMake infrastructure.

* Stanislav Brabec for an Autotools infrastructure, which
  became the basis for the Meson/CMake ones.

* Jens Korte for fixing up the README.

* All the people who submitted distribution-specific patches.


## 1.0.8 (13 Jul 19)

* Accept as many selectors as the file format allows.
  This relaxes the fix for CVE-2019-12900 from 1.0.7
  so that Bzip2 allows decompression of `.bz2` files that
  use (too) many selectors again.

* Fix handling of large (> 4GB) files on Windows. (Phil Ross)

* Cleanup of `bzdiff` script so it doesn't use any bash extensions.
  (Led)

* Cleanup of `bzgrep` script so it handle multiple archives
  correctly. (Kristýna Streitová)

* There is now a bz2-files test suite at
  https://sourceware.org/git/bzip2-tests.git


## 1.0.7 (27 Jun 19)

* Fix undefined behavior in the macros `SET_BH`, `CLEAR_BH`, & `ISSET_BH`
  with the shift-left operator (Paul Kehrer).

* `bunzip2`: Fix return value when combining `--test` (`-t`) and `-q`.

* `bzip2recover`: Fix buffer overflow for large `argv[0]`. (Ivana Varekova)
  https://bugzilla.redhat.com/show_bug.cgi?id=226979

* CVE-2016-3189 - Fix use-after-free in `bzip2recover`. (Jakub Martisko)
  https://bugzilla.redhat.com/show_bug.cgi?id=1319648

* CVE-2019-12900 - Make sure `nSelectors` is not out of range.
  Found through fuzzing karchive. (Albert Astals Cid)


## 1.0.6 (6 Sept 10)

* CVE-2010-0405: Security fix. This was reported by Mikolaj Izdebski.

* Make the documentation build on Ubuntu 10.04


## 1.0.5 (10 Dec 07)

Security fix only.  Fixes CERT-FI 20469 as it applies to bzip2.


## 1.0.4 (20 Dec 06)

Fixes some minor bugs since the last version, 1.0.3.

* Fix file permissions race problem (CAN-2005-0953).

* Avoid possible segfault in BZ2_bzclose.  From Coverity's NetBSD
  scan.

* 'const'/prototype cleanups in the C code.

* Change default install location to /usr/local, and handle multiple
  'make install's without error.

* Sanitise file names more carefully in bzgrep.  Fixes CAN-2005-0758
  to the extent that applies to bzgrep.

* Use 'mktemp' rather than 'tempfile' in bzdiff.

* Tighten up a couple of assertions in blocksort.c following automated
  analysis.

* Fix minor doc/comment bugs.


## 1.0.3 (15 Feb 05)

Fixes some minor bugs since the last version, 1.0.2.

* Further robustification against corrupted compressed data.
  There are currently no known bitstreams which can cause the
  decompressor to crash, loop or access memory which does not
  belong to it.  If you are using bzip2 or the library to
  decompress bitstreams from untrusted sources, an upgrade
  to 1.0.3 is recommended.  This fixes CAN-2005-1260.

* The documentation has been converted to XML, from which html
  and pdf can be derived.

* Various minor bugs in the documentation have been fixed.

* Fixes for various compilation warnings with newer versions of
  gcc, and on 64-bit platforms.

* The BZ_NO_STDIO cpp symbol was not properly observed in 1.0.2.
  This has been fixed.


## 1.0.2

A bug fix release, addressing various minor issues which have appeared
in the 18 or so months since 1.0.1 was released.  Most of the fixes
are to do with file-handling or documentation bugs.  To the best of my
knowledge, there have been no data-loss-causing bugs reported in the
compression/decompression engine of 1.0.0 or 1.0.1.

Note that this release does not improve the rather crude build system
for Unix platforms.  The general plan here is to autoconfiscate/
libtoolise 1.0.2 soon after release, and release the result as 1.1.0
or perhaps 1.2.0.  That, however, is still just a plan at this point.

Here are the changes in 1.0.2.  Bug-reporters and/or patch-senders in
parentheses.

* Fix an infinite segfault loop in 1.0.1 when a directory is
  encountered in -f (force) mode.
     (Trond Eivind Glomsrod, Nicholas Nethercote, Volker Schmidt)

* Avoid double fclose() of output file on certain I/O error paths.
     (Solar Designer)

* Don't fail with internal error 1007 when fed a long stream (> 48MB)
  of byte 251.  Also print useful message suggesting that 1007s may be
  caused by bad memory.
     (noticed by Juan Pedro Vallejo, fixed by me)

* Fix uninitialised variable silly bug in demo prog dlltest.c.
     (Jorj Bauer)

* Remove 512-MB limitation on recovered file size for bzip2recover
  on selected platforms which support 64-bit ints.  At the moment
  all GCC supported platforms, and Win32.
     (me, Alson van der Meulen)

* Hard-code header byte values, to give correct operation on platforms
  using EBCDIC as their native character set (IBM's OS/390).
     (Leland Lucius)

* Copy file access times correctly.
     (Marty Leisner)

* Add distclean and check targets to Makefile.
     (Michael Carmack)

* Parameterise use of ar and ranlib in Makefile.  Also add $(LDFLAGS).
     (Rich Ireland, Bo Thorsen)

* Pass -p (create parent dirs as needed) to mkdir during make install.
     (Jeremy Fusco)

* Dereference symlinks when copying file permissions in -f mode.
     (Volker Schmidt)

* Majorly simplify implementation of uInt64_qrm10.
     (Bo Lindbergh)

* Check the input file still exists before deleting the output one,
  when aborting in cleanUpAndFail().
     (Joerg Prante, Robert Linden, Matthias Krings)

Also a bunch of patches courtesy of Philippe Troin, the Debian maintainer
of bzip2:

* Wrapper scripts (with manpages): bzdiff, bzgrep, bzmore.

* Spelling changes and minor enhancements in bzip2.1.

* Avoid race condition between creating the output file and setting its
  interim permissions safely, by using fopen_output_safely().
  No changes to bzip2recover since there is no issue with file
  permissions there.

* do not print senseless report with -v when compressing an empty
  file.

* bzcat -f works on non-bzip2 files.

* do not try to escape shell meta-characters on unix (the shell takes
  care of these).

* added --fast and --best aliases for -1 -9 for gzip compatibility.


## 1.0.1

* Modified dlltest.c so it uses the new BZ2_ naming scheme.
* Modified makefile-msc to fix minor build probs on Win2k.
* Updated README.COMPILATION.PROBLEMS.

There are no functionality changes or bug fixes relative to version
1.0.0.  This is just a documentation update + a fix for minor Win32
build problems.  For almost everyone, upgrading from 1.0.0 to 1.0.1 is
utterly pointless.  Don't bother.


## 1.0

Several minor bugfixes and enhancements:

* Large file support.  The library uses 64-bit counters to
  count the volume of data passing through it.  bzip2.c
  is now compiled with -D_FILE_OFFSET_BITS=64 to get large
  file support from the C library.  -v correctly prints out
  file sizes greater than 4 gigabytes.  All these changes have
  been made without assuming a 64-bit platform or a C compiler
  which supports 64-bit ints, so, except for the C library
  aspect, they are fully portable.

* Decompression robustness.  The library/program should be
  robust to any corruption of compressed data, detecting and
  handling _all_ corruption, instead of merely relying on
  the CRCs.  What this means is that the program should
  never crash, given corrupted data, and the library should
  always return BZ_DATA_ERROR.

* Fixed an obscure race-condition bug only ever observed on
  Solaris, in which, if you were very unlucky and issued
  control-C at exactly the wrong time, both input and output
  files would be deleted.

* Don't run out of file handles on test/decompression when
  large numbers of files have invalid magic numbers.

* Avoid library namespace pollution.  Prefix all exported
  symbols with BZ2_.

* Minor sorting enhancements from my DCC2000 paper.

* Advance the version number to 1.0, so as to counteract the
  (false-in-this-case) impression some people have that programs
  with version numbers less than 1.0 are in some way, experimental,
  pre-release versions.

* Create an initial Makefile-libbz2_so to build a shared library.
  Yes, I know I should really use libtool et al ...

* Make the program exit with 2 instead of 0 when decompression
  fails due to a bad magic number (ie, an invalid bzip2 header).
  Also exit with 1 (as the manual claims :-) whenever a diagnostic
  message would have been printed AND the corresponding operation
  is aborted, for example
     bzip2: Output file xx already exists.
  When a diagnostic message is printed but the operation is not
  aborted, for example
     bzip2: Can't guess original name for wurble -- using wurble.out
  then the exit value 0 is returned, unless some other problem is
  also detected.

  I think it corresponds more closely to what the manual claims now.


## 0.9.5d

The only functional change is to make bzlibVersion() in the library
return the correct string.  This has no effect whatsoever on the
functioning of the bzip2 program or library.  Added a couple of casts
so the library compiles without warnings at level 3 in MS Visual
Studio 6.0.  Included a Y2K statement in the file Y2K_INFO.  All other
changes are minor documentation changes.


## 0.9.5c

Changed BZ_N_OVERSHOOT to be ... + 2 instead of ... + 1.  The + 1
version could cause the sorted order to be wrong in some extremely
obscure cases.  Also changed setting of quadrant in blocksort.c.


## 0.9.5b

Open stdin/stdout in binary mode for DJGPP.


## 0.9.5a

Major change: add a fallback sorting algorithm (blocksort.c)
to give reasonable behaviour even for very repetitive inputs.
Nuked --repetitive-best and --repetitive-fast since they are
no longer useful.

Minor changes: mostly a whole bunch of small changes/
bugfixes in the driver (bzip2.c).  Changes pertaining to the
user interface are:

   allow decompression of symlink'd files to stdout
   decompress/test files even without .bz2 extension
   give more accurate error messages for I/O errors
   when compressing/decompressing to stdout, don't catch control-C
   read flags from BZIP2 and BZIP environment variables
   decline to break hard links to a file unless forced with -f
   allow -c flag even with no filenames
   preserve file ownerships as far as possible
   make -s -1 give the expected block size (100k)
   add a flag -q --quiet to suppress nonessential warnings
   stop decoding flags after --, so files beginning in - can be handled
   resolved inconsistent naming: bzcat or bz2cat ?
   bzip2 --help now returns 0

Programming-level changes are:

   fixed syntax error in GET_LL4 for Borland C++ 5.02
   let bzBuffToBuffDecompress return BZ_DATA_ERROR{_MAGIC}
   fix overshoot of mode-string end in bzopen_or_bzdopen
   wrapped bzlib.h in #ifdef __cplusplus ... extern "C" { ... }
   close file handles under all error conditions
   added minor mods so it compiles with DJGPP out of the box
   fixed Makefile so it doesn't give problems with BSD make
   fix uninitialised memory reads in dlltest.c

Summary:

   * Compression speed is much less sensitive to the input
     data than in previous versions.  Specifically, the very
     slow performance caused by repetitive data is fixed.
   * Many small improvements in file and flag handling.
   * A Y2K statement.


## 0.9.0c

Fixed some problems in the library pertaining to some boundary cases.
This makes the library behave more correctly in those situations.  The
fixes apply only to features (calls and parameters) not used by
bzip2.c, so the non-fixedness of them in previous versions has no
effect on reliability of bzip2.c.

In bzlib.c:
   * made zero-length BZ_FLUSH work correctly in bzCompress().
   * fixed bzWrite/bzRead to ignore zero-length requests.
   * fixed bzread to correctly handle read requests after EOF.
   * wrong parameter order in call to bzDecompressInit in
     bzBuffToBuffDecompress.  Fixed.

In compress.c:
   * changed setting of nGroups in sendMTFValues() so as to
     do a bit better on small files.  This _does_ effect
     bzip2.c.


## 0.9.0b

Fixed a problem with error reporting in bzip2.c.  This does not effect
the library in any way.  Problem is: versions 0.9.0 and 0.9.0a (of the
program proper) compress and decompress correctly, but give misleading
error messages (internal panics) when an I/O error occurs, instead of
reporting the problem correctly.  This shouldn't give any data loss
(as far as I can see), but is confusing.

Made the inline declarations disappear for non-GCC compilers.


## 0.9.0a

Removed 'ranlib' from Makefile, since most modern Unix-es
don't need it, or even know about it.


## 0.9.0

First version after 0.1pl2.

   * Approx 10% faster compression, 30% faster decompression
   * -t (test mode) is a lot quicker
   * Can decompress concatenated compressed files
   * Programming interface, so programs can directly read/write .bz2 files
   * Less restrictive (BSD-style) licensing
   * Flag handling more compatible with GNU gzip
   * Much more documentation, i.e., a proper user manual
   * Hopefully, improved portability (at least of the library)



 ------------------------------------------------------------------
 This file is part of bzip2/libbzip2, a program and library for
 lossless, block-sorting data compression.

 bzip2/libbzip2 version 1.1.0 of 6 September 2010
 Copyright (C) 1996-2010 Julian Seward <jseward@acm.org>

 Please read the WARNING, DISCLAIMER and PATENTS sections in the
 README file.

 This program is released under the terms of the license contained
 in the file LICENSE.
 ------------------------------------------------------------------
