Bzip2
=====

This is Bzip2/libbz2; a program and library for lossless, block-sorting data
compression.

## About this repository

This repository combines:

* the current development code of bzip2 from
  [gitlab.com/bzip2/bzip2](https://gitlab.com/bzip2/bzip2) (the 1.1 line,
  `master` branch), merged with its full history;
* the fixes made since then on the 1.0.x line at
  [sourceware.org/git/bzip2.git](https://sourceware.org/git/bzip2.git),
  including CVE-2026-42250;
* the Windows-friendly CMake packaging of
  [cpp-pm/bzip2](https://github.com/cpp-pm/bzip2) (Hunter), so that other
  projects can use `find_package(BZip2 CONFIG)` with the `BZip2::bz2` target.

On top of that it fixes problems found in all of them, and builds and tests on
Windows (MSVC x64/x86/ARM64, MinGW), Linux (GCC, Clang, ARM64, sanitizers,
valgrind) and macOS on every change. See [NEWS.md](NEWS.md) for the list.

The compression algorithm is unchanged from 1.0.8, so the `.bz2` files it
makes are byte-for-byte the same as those of bzip2 1.0.x. The function names and structures of the API
are unchanged too, and on Windows the calling convention matches the official
`libbz2.dll`. Two things differ from some older builds: on Linux the library
is `libbz2.so.1` (build with `-DUSE_OLD_SONAME=ON` for an extra
`libbz2.so.1.0`), and 32-bit Windows programs built against the cpp-pm/Hunter
header must be rebuilt (see [NEWS.md](NEWS.md)).

Windows builds (x64, x86 and ARM64: the programs, `bz2.dll`, the static
library and the CMake package) are on the
[Releases page](https://github.com/Ayrton09/bzip2/releases/latest), with their
SHA-256 hashes and a build provenance attestation.

Quick start:

```sh
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build --config Release
ctest --test-dir build -C Release
cmake --install build --config Release --prefix <where>
```

```cmake
find_package(BZip2 CONFIG REQUIRED)
target_link_libraries(my_app PRIVATE BZip2::BZip2)
```

See [COMPILING.md](COMPILING.md) for every option and for Meson. Please report
problems in this repository's issues, and security problems as described in
[SECURITY.md](SECURITY.md).

## Upstream README

The rest of this file is upstream's README. Where it mentions GitLab, it means
upstream's project; problems with this repository go to its own issues.

This document pertains to the Bzip2 feature development effort hosted on
[GitLab.com](https://gitlab.com/bzip2/bzip2).

The documentation here may differ from that on the Bzip2 1.0.x project page
maintained by Mark Wielaard on[sourceware.org](https://sourceware.org/bzip2/).

Copyright (C) 1996-2019 Julian Seward <jseward@acm.org>

Copyright (C) 2019-2020 Federico Mena Quintero <federico@gnome.org>

Copyright (C) 2021 [Micah Snyder](https://gitlab.com/micahsnyder).

Please read the [WARNING](#warning), [DISCLAIMER](#disclaimer) and
[PATENTS](#patents) sections in this file for important information.

This program is released under the terms of the license contained in the
[COPYING](COPYING) file.

------------------------------------------------------------------

This version is fully compatible with the previous public releases.

Complete documentation is available in Postscript form (manual.ps),
PDF (manual.pdf) or HTML (manual.html).  A plain-text version of the
manual page is available as bzip2.txt.

## Community Code of Conduct

There is a code of conduct for contributors to Bzip2/libbz2.
Please see the [`code-of-conduct.md`](code-of-conduct.md) file.

## Contributing to Bzip2's development

The Bzip2 project is hosted on GitLab for feature development work.
It can be found at https://gitlab.com/bzip2/bzip2

Changes to be included in the next feature version are committed to the
`master` branch.

Feature releases are maintained in `release/*` branches.

Long-term feature and experimental development will occur in feature branches.
*Feature branches are unstable.* Feature branches may be rebased and force-
pushed on occasion to keep them up-to-date and to resolve merge conflicts.

The `rustify` branch is a feature branch that represents an effort to
gradually port Bzip2 to [Rust](https://www.rust-lang.org).

## Report a Bug

Please report bugs via [GitLab Issues](https://gitlab.com/bzip2/bzip2/issues).

Before you create a new issue, please verify that no one else has already
reported the same issue.

## Compiling Bzip2 and libbz2

Please see the [`COMPILING.md`](COMPILING.md) file for details.
This includes instructions for building using Meson or CMake.

## WARNING

This program and library (attempts to) compress data by performing several
non-trivial transformations on it. Unless you are 100% familiar with *all* the
algorithms contained herein, and with the consequences of modifying them, you
should NOT meddle with the compression or decompression machinery.
Incorrect changes can and very likely *will* lead to disastrous loss of data.

**Please contact the maintainers if you want to modify the algorithms.**

## DISCLAIMER

**I TAKE NO RESPONSIBILITY FOR ANY LOSS OF DATA ARISING FROM THE USE OF THIS
PROGRAM/LIBRARY, HOWSOEVER CAUSED.**

Every compression of a file implies an assumption that the compressed file can
be decompressed to reproduce the original. Great efforts in design, coding and
testing have been made to ensure that this program works correctly.

However, the complexity of the algorithms, and, in particular, the presence of
various special cases in the code which occur with very low but non-zero
probability make it impossible to rule out the possibility of bugs remaining in
the program.

DO NOT COMPRESS ANY DATA WITH THIS PROGRAM UNLESS YOU ARE PREPARED TO ACCEPT
THE POSSIBILITY, HOWEVER SMALL, THAT THE DATA WILL NOT BE RECOVERABLE.

That is not to say this program is inherently unreliable.
Indeed, I very much hope the opposite is true.
Bzip2/libbz2 has been carefully constructed and extensively tested.

## PATENTS

To the best of my knowledge, Bzip2/libbz2 does not use any patented algorithms.
However, I do not have the resources to carry out a patent search.
Therefore I cannot give any guarantee of the above statement.

## Maintainers

As of June 2021, [Micah Snyder](https://gitlab.com/micahsnyder) is the
maintainer of Bzip2/libbz2 for feature development work (I.e. versions 1.1+).

The Bzip2 feature development project is hosted on GitLab and can be found at
https://gitlab.com/bzip2/bzip2

Bzip2 version 1.0 is maintained by [Mark Wielaard](https://www.klomp.org/mark/)
at Sourceware and can be found at https://sourceware.org/git/?p=bzip2.git

### Special thanks

Thanks to Julian Seward, the original author of Bzip2/libbz2, for creating the
program and making it a very compelling alternative to previous compression
programs back in the early 2000's. Thanks to Julian also for letting Federico,
Mark, and Micah carry on with the maintainership of the program.
