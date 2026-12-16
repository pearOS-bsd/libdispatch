# Provenance — what was taken from other projects

Everything under `upstream/` is unmodified source of other open projects, copied for study and as the starting point of our implementation.  Each folder keeps the licence files it came with.  Our own changes are made outside `upstream/` (or marked in the file).  Sources only: binary files and files over 1 MB were left out.

| folder | origin | commit | licence | files |
|---|---|---|---|---|
| `upstream/libdispatch` | apple-oss-distributions/libdispatch | `701f4d1` (tag libdispatch-1542.100.32) | Apache-2.0 | 223+ |
| `upstream/swift-corelibs-libdispatch` | swiftlang/swift-corelibs-libdispatch | `20b4c8b` | Apache-2.0 (with the Swift runtime library exception): the port to FreeBSD and Linux | 269 (2840 KB) |

`src/client_callout.mm` is `upstream/libdispatch/src/client_callout.mm` (Apache-2.0, header kept), marked "Modified for pearOS".
