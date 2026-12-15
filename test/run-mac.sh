#!/bin/sh
# SPDX-License-Identifier: BSD-2-Clause
# run-mac.sh DYLIB   (on macOS with the command line tools)
# Builds the test programs (C, Objective-C with Foundation, Swift concurrency) and copies some of Apple's own tools, runs each with Apple's libdispatch and with DYLIB in its place (DYLD_LIBRARY_PATH: the override macOS itself supports for
# libdispatch), checks that ours really was loaded, and requires the same output.  Changes nothing on the system.
D=$(cd "$(dirname "$0")" && pwd); LIB=$1; [ -f "$LIB" ] || { echo "usage: $0 libdispatch.dylib"; exit 2; }
T=$(mktemp -d /tmp/pear-dispatch.XXXXXX) || exit 1; trap 'rm -rf $T' EXIT
mkdir $T/lib; cp "$LIB" $T/lib/libdispatch.dylib; codesign -f -s - $T/lib/libdispatch.dylib || exit 1
clang -w -O1 $D/dispatch_test.c -o $T/dispatch_test || exit 1
clang -w -O1 -fno-objc-arc $D/foundation_test.m -framework Foundation -o $T/foundation_test || exit 1
swiftc -O -parse-as-library $D/swift_test.swift -o $T/swift_test || exit 1
# programs of Apple's system, copied and signed ad hoc so that DYLD_LIBRARY_PATH applies to them; they print what they did
for p in /usr/bin/curl /usr/bin/sips /usr/bin/ditto /usr/bin/plutil /usr/bin/defaults; do cp $p $T/ && codesign -f -s - $T/$(basename $p) 2>/dev/null; done
printf 'P6 64 64 255\n' > $T/in.ppm; head -c 12288 /dev/zero >> $T/in.ppm
mkdir -p $T/tree/a/b; for i in 1 2 3 4 5 6 7 8; do echo pear$i > $T/tree/a/b/f$i; done
cat > $T/apple_tools <<EOF
#!/bin/sh
export DYLD_LIBRARY_PATH=\$LIBDIR
[ -z "\$LIBDIR" ] || echo "dispatch_async is in \$LIBDIR/libdispatch.dylib" >&2
$T/curl -s file:///etc/shells
$T/curl -s -o /dev/null -w 'https %{http_code}\n' https://github.com/robots.txt
$T/sips -s format png $T/in.ppm --out $T/out.png >/dev/null && $T/sips -g pixelWidth -g format $T/out.png | tail -2
rm -rf $T/copy $T/z.zip; $T/ditto -c -k $T/tree $T/z.zip && $T/ditto -x -k $T/z.zip $T/copy && cat $T/copy/a/b/*
echo '{"a":[1,2]}' | $T/plutil -convert xml1 -o - -
$T/defaults write org.pearos.dispatch-tools k -int 5 && $T/defaults read org.pearos.dispatch-tools k; $T/defaults delete org.pearos.dispatch-tools
EOF
chmod +x $T/apple_tools
[ -n "$KEEP" ] && mkdir -p "$KEEP" && cp $T/dispatch_test $T/foundation_test $T/swift_test "$KEEP"/	# KEEP=dir: the test programs, for the run under darwinator (test/darwinator-vm.sh)
rc=0
for t in dispatch_test foundation_test swift_test apple_tools; do
	LIBDIR= $T/$t > $T/$t.apple 2> $T/$t.apple.err; a=$?
	if [ $t = apple_tools ]; then	# a shell script would drop DYLD_* (SIP): the script sets it for each program
		LIBDIR=$T/lib DYLD_PRINT_LIBRARIES=1 $T/$t > $T/$t.ours 2> $T/$t.ours.err; o=$?
	else
		DYLD_LIBRARY_PATH=$T/lib DYLD_PRINT_LIBRARIES=1 $T/$t > $T/$t.ours 2> $T/$t.ours.err; o=$?
	fi
	echo "== $t: Apple's exit $a, ours exit $o"
	grep "dispatch_async is in" $T/$t.apple.err $T/$t.ours.err | sed "s|.*/$t\.||"
	# the Swift program and Apple's tools do not say it themselves: dyld's list of loaded images does
	grep -q "dispatch_async is in $T/lib/libdispatch.dylib\|dispatch_async is in /private$T/lib/libdispatch.dylib\|dyld.*<.*> .*$(basename $T)/lib/libdispatch.dylib" $T/$t.ours.err || { echo "FAIL: ours was not the library in use"; rc=1; }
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
[ -n "$SHOW" ] && cat $T/dispatch_test.ours $T/foundation_test.ours $T/swift_test.ours $T/apple_tools.ours
exit $rc
