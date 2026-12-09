# Security policy

## Supported versions

Only the latest commit on `main` (and the latest release, once there are
releases) gets fixes.

## Reporting a vulnerability

Please **do not open a public issue** for security problems.

Report them privately through GitHub instead:
[Report a vulnerability](https://github.com/Ayrton09/bzip2/security/advisories/new)
(Security tab → *Report a vulnerability*).

Useful things to include:

- the commit or version (`bzip2 --version`);
- the platform and compiler;
- the smallest `.bz2` file or input that triggers it, and the exact command
  or API calls.

You should get an answer within a week. Once the problem is confirmed it is
fixed here, and if it also affects upstream bzip2 it is reported there
([gitlab.com/bzip2/bzip2](https://gitlab.com/bzip2/bzip2)) as well. The
advisory is made public with credit to you, unless you prefer to stay
anonymous.

## Scope

bzip2 decompresses data that often comes from strangers, so these count as
security problems:

- a crafted `.bz2` file that makes the library or the programs read or write
  out of bounds, crash, hang, or use unbounded memory;
- `bzip2` or `bzip2recover` overwriting, deleting or following a file they
  should not touch;
- a decompression that silently returns wrong data instead of an error.

A damaged file that is refused with an error (exit code 2, or a negative
`BZ_*` code from the library) is the expected behaviour, not a vulnerability.
