# libdispatch

Grand Central Dispatch (queues, workqueues, sources) built for the pearOS system layer on top of the `darwinator` workqueue and kqueue emulation.

**Status: `libdispatch.dylib` builds as Mach-O with the same 408 exported symbols as macOS 26.7.2** (branch `feat/macho-dylib`).

* Build (FreeBSD, llvm21, no file of Apple's binaries): `sh tools/build.sh HDRS OUT`, where `HDRS` is the work directory of `pearOS-bsd/dyld` `tools/sdk/build-dyld.sh`.
  Sources: Apple's libdispatch-1542.100.32 in `upstream/libdispatch` (the Mac has 1542.160.2, not published); the flags follow its Xcode project.
* Ours (`src/`): `dispatch_queue_get_threadid_4wdt` (not in the public sources; written from the behaviour of Apple's build), the `work_interval_instance_*`
  calls of interval workgroups (not in the open libsyscall; on top of `work_interval_notify`, telemetry returns "not supported"), `client_callout.mm`
  (Apple's, without `internal.h`, which does not compile as C++ with LLVM 21).
* Test on macOS: `sh test/run-mac.sh libdispatch.dylib` runs two programs with Apple's library and with ours in its place (`DYLD_LIBRARY_PATH`, nothing on the
  system is changed), checks that ours was loaded and requires identical output.  CI does both steps.
* Not yet: run under darwinator on our own libSystem (needs `libobjc`, `libc++abi` and more libSystem exports in one root); introspection and profile
  variants; Swift overlay (`libswiftDispatch`); arm64.

Source: apple-oss-distributions/libdispatch (Apache 2.0).

## Upstream sources (starting point)
`upstream/` holds unmodified source of other open projects (see [PROVENANCE.md](PROVENANCE.md): origin, commit, licence), taken so that this repository starts from working code instead of from nothing.  Our own work goes beside it, not inside it.
The survey of the projects these come from: https://github.com/pearOS-bsd/docs/blob/main/development/EXISTING-PROJECTS.md
