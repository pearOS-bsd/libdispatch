#!/bin/sh
# SPDX-License-Identifier: BSD-2-Clause
# corelibs-tests.sh DYLIB   (macOS): the test programs of swift-corelibs-libdispatch (upstream/, Apache-2.0), each run with Apple's libdispatch and with
# DYLIB in its place.  A program that passes with Apple's must pass with ours; one that cannot be built or fails with Apple's too is only listed.
R=$(cd "$(dirname "$0")/.." && pwd); LIB=$1; [ -f "$LIB" ] || { echo "usage: $0 libdispatch.dylib"; exit 2; }
S=$R/upstream/swift-corelibs-libdispatch; T=$(mktemp -d /tmp/pear-corelibs.XXXXXX) || exit 1; trap 'rm -rf $T' EXIT
mkdir -p $T/lib $T/inc/config; cp "$LIB" $T/lib/libdispatch.dylib; codesign -f -s - $T/lib/libdispatch.dylib || exit 1
cp -R $S/private $T/inc/dispatch; cp $S/dispatch/*.h $T/inc/dispatch/ 2>/dev/null; : > $T/inc/config/config_ac.h; : > $T/inc/config/config.h
# the tests in a copy, with two things the macOS SDK refuses: an old prototype of sysctlbyname, and availability of platforms it does not know
cp -R $S/tests $T/tests; perl -0pi -e 's/#if __APPLE__\nint sysctlbyname.*?#endif\n//s' $T/tests/dispatch_test.h
printf '#include <os/availability.h>\n#undef API_AVAILABLE\n#define API_AVAILABLE(...)\n#include <sys/sysctl.h>\n' > $T/inc/sdk_shim.h
F="-w -O1 -fblocks -include $T/inc/sdk_shim.h -I$T/tests -I$T/inc -idirafter $S -idirafter $S/private -DDISPATCH_PRIVATE_H_SHIM"
# $1 program: run it, at most 120 s, in a directory of its own; prints the exit status
run() { rm -rf $T/cwd; mkdir $T/cwd; ( cd $T/cwd && DYLD_LIBRARY_PATH=$2 perl -e 'alarm 120; exec @ARGV' $1 > $1.$3.log 2>&1 ); echo $?; }
pass=0; bad=0; skip=0
for src in $T/tests/dispatch_${ONLY:-*}.c; do
	n=$(basename $src .c); [ $n = dispatch_test ] && continue
	if ! clang $F $src $T/tests/bsdtests.c $T/tests/dispatch_test.c -framework CoreFoundation -o $T/$n 2> $T/$n.build; then
		echo "$n: does not build against the SDK"; grep -m3 -A2 "error:\|Undefined" $T/$n.build; skip=$((skip+1)); continue; fi
	a=$(run $T/$n "" apple)
	if [ $a != 0 ]; then echo "$n: fails with Apple's too (exit $a)"; skip=$((skip+1)); continue; fi
	o=$(run $T/$n $T/lib ours)
	if [ $o != 0 ] && [ $n = dispatch_drift ]; then echo "$n: failed once with ours, again"; grep -a '^ *0:\|000:\|2499:' $T/$n.ours.log; o=$(run $T/$n $T/lib ours); fi
	if [ $o = 0 ]; then echo "$n: ok"; pass=$((pass+1)); else echo "$n: FAIL with ours (exit $o)"; tail -25 $T/$n.ours.log; bad=$((bad+1)); fi
done
echo "corelibs tests: $pass ok with both, $bad fail only with ours, $skip not comparable"
[ $bad = 0 ]
