#!/bin/sh
# SPDX-License-Identifier: BSD-2-Clause
# run-mac.sh DYLIB   (on macOS with the command line tools)
# Builds the two test programs, runs each with Apple's libdispatch and with DYLIB in its place (DYLD_LIBRARY_PATH: the override macOS itself supports for
# libdispatch), checks that ours really was loaded, and requires the same output.  Changes nothing on the system.
D=$(cd "$(dirname "$0")" && pwd); LIB=$1; [ -f "$LIB" ] || { echo "usage: $0 libdispatch.dylib"; exit 2; }
T=$(mktemp -d /tmp/pear-dispatch.XXXXXX) || exit 1; trap 'rm -rf $T' EXIT
mkdir $T/lib; cp "$LIB" $T/lib/libdispatch.dylib; codesign -f -s - $T/lib/libdispatch.dylib || exit 1
clang -w -O1 $D/dispatch_test.c -o $T/dispatch_test || exit 1
clang -w -O1 -fno-objc-arc $D/foundation_test.m -framework Foundation -o $T/foundation_test || exit 1
rc=0
for t in dispatch_test foundation_test; do
	$T/$t > $T/$t.apple 2> $T/$t.apple.err; a=$?
	DYLD_LIBRARY_PATH=$T/lib DYLD_PRINT_LIBRARIES=1 $T/$t > $T/$t.ours 2> $T/$t.ours.err; o=$?
	echo "== $t: Apple's exit $a, ours exit $o"
	grep "dispatch_async is in" $T/$t.apple.err $T/$t.ours.err | sed "s|.*/$t\.||"
	grep -q "dispatch_async is in $T/lib/libdispatch.dylib\|dispatch_async is in /private$T/lib/libdispatch.dylib" $T/$t.ours.err || { echo "FAIL: ours was not the library in use"; rc=1; }
	# dispatch_queue_get_threadid_4wdt appeared in macOS 26: on an older system only ours has it
	if [ "$(sw_vers -productVersion | cut -d. -f1)" -lt 26 ]; then sed -i '' '/^threadid_4wdt/d' $T/$t.apple $T/$t.ours; fi
	if diff $T/$t.apple $T/$t.ours > $T/$t.diff && [ $a = $o ]; then echo "same output, $(grep -c ' ok$' $T/$t.ours) ok, $(grep -c FAIL $T/$t.ours) FAIL"; else
		echo "DIFFERENT:"; cat $T/$t.diff; tail -20 $T/$t.ours.err | grep -v "^dyld\[" ; rc=1; fi
	if [ $o != 0 ]; then
		rc=1
		echo "-- backtrace with ours:"
		lldb --batch -o "settings set target.env-vars DYLD_LIBRARY_PATH=$T/lib" -o run -k "bt all" -k quit $T/$t 2>&1 | tail -60
	fi
done
[ -n "$SHOW" ] && cat $T/dispatch_test.ours $T/foundation_test.ours
exit $rc
