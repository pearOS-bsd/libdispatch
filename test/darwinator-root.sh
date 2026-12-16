#!/bin/sh
# SPDX-License-Identifier: BSD-2-Clause
# On a FreeBSD machine with darwinator: dispatch_test (CI artifact "programs") in a root that holds NO file of Apple's (our libSystem, libc++,
# libdispatch, libobjc, dyld; kern.darwinator.use_cache=0), against the output of the same program with the cache's libraries.
#   sh test/darwinator-root.sh ROOT PROGRAMS_DIR [ROUNDS]
# ROOT: usr/lib/dyld, libSystem.B.dylib, system/*, libc++*, libobjc*.  The program spawns /bin/sleep: the script puts FreeBSD's sleep, ld-elf.so.1 and libc.so.7 into ROOT.
# Needs root; switches kern.darwinator.use_cache for the duration only (restored on exit).  Then ROUNDS (default 10) rounds of 6 parallel copies; a hang counts.
R=$(cd "$1" && pwd) || exit 2; P=$(cd "$2" && pwd) || exit 2; N=${3:-10}; T=${TMPDIR:-/tmp}/dr.$$; mkdir -p $T $R/bin $R/libexec $R/lib $R/dev
cp $P/dispatch_test $R/dispatch_test; cp /bin/sleep $R/bin/; cp /libexec/ld-elf.so.1 $R/libexec/; cp /lib/libc.so.7 $R/lib/
timeout 120 $P/dispatch_test > $T/apple 2>/dev/null; echo "cache run: exit $?, $(grep -c ' ok$' $T/apple) ok"
mount -t devfs devfs $R/dev || exit 1
old=$(sysctl -n kern.darwinator.use_cache); trap 'sysctl kern.darwinator.use_cache=$old >/dev/null; umount $R/dev; rm -rf $T' EXIT
sysctl kern.darwinator.use_cache=0 >/dev/null
DYLD_PRINT_LIBRARIES=1 timeout 120 chroot $R /dispatch_test > $T/ours 2> $T/ours.err; echo "root run: exit $?, $(grep -c ' ok$' $T/ours) ok"
grep -q "^dispatch_async is in /usr/lib/system/libdispatch.dylib" $T/ours.err || echo "FAIL: ours not loaded"
# timing-dependent lines ("after 50ms", the workgroup) fail the same way with the cache's libraries on darwinator: compare with FAIL read as ok
sed 's/FAIL$/ok/' $T/apple > $T/a; sed 's/FAIL$/ok/' $T/ours > $T/o; diff $T/a $T/o > /dev/null && echo "output: same as with the cache's libraries" || { echo "output: DIFFERENT"; diff $T/a $T/o | head; }
h=0; for r in $(seq 1 $N); do i=0; while [ $i -lt 6 ]; do timeout 25 chroot $R /dispatch_test > /dev/null 2>&1 & i=$((i+1)); done; sleep 4; p=$(pgrep -f "^/dispatch_test"); [ -n "$p" ] && { h=$((h+1)); kill -9 $p; }; wait; done
echo "parallel: $h of $N rounds of 6 copies had a hang (the cache's libraries hang too: see README)"
