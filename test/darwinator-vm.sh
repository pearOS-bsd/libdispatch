#!/bin/sh
# SPDX-License-Identifier: BSD-2-Clause
# On a pearOS / FreeBSD machine with darwinator loaded (kern.darwinator.dyld=1) and the Mac's cache mounted:
#   sh test/darwinator-vm.sh LIBDISPATCH_DIR PROGRAMS_DIR
# LIBDISPATCH_DIR holds libdispatch.dylib (our build); PROGRAMS_DIR holds dispatch_test and foundation_test (CI artifact "programs", built on a Mac).
# Each program runs with the cache's libdispatch and with ours in its place (DYLD_LIBRARY_PATH); ours must be the image dyld loaded and the output must be the same.
L=$(cd "$1" && pwd) || exit 2; P=$(cd "$2" && pwd) || exit 2; rc=0
for t in dispatch_test foundation_test; do
	[ -x $P/$t ] || { echo "missing $P/$t"; rc=1; continue; }
	timeout 300 $P/$t > /tmp/dd.$t.apple 2>/tmp/dd.$t.apple.err; a=$?
	DYLD_LIBRARY_PATH=$L DYLD_PRINT_LIBRARIES=1 timeout 300 $P/$t > /tmp/dd.$t.ours 2>/tmp/dd.$t.ours.err; o=$?
	grep -q "$L/libdispatch.dylib" /tmp/dd.$t.ours.err || { echo "FAIL $t: ours was not loaded"; rc=1; }
	if diff /tmp/dd.$t.apple /tmp/dd.$t.ours > /tmp/dd.$t.diff && [ $a = $o ]; then echo "$t: same output (exit $a, $(grep -c ' ok$' /tmp/dd.$t.ours) ok, $(grep -c FAIL /tmp/dd.$t.ours) FAIL)"; else echo "$t: DIFFERENT (exit $a vs $o)"; head -20 /tmp/dd.$t.diff; rc=1; fi
done
exit $rc
