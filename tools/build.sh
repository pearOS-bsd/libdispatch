#!/bin/sh
# SPDX-License-Identifier: BSD-2-Clause (our script; the sources it compiles are Apple's libdispatch, Apache-2.0, in upstream/libdispatch)
# libdispatch.dylib as Mach-O, on FreeBSD, with no file of Apple's binaries:
#   sh tools/build.sh HDRS OUT
#   HDRS: the work directory of pearOS-bsd/dyld tools/sdk/build-dyld.sh (open header tree and migcom)
#   OUT:  a root directory that gets usr/lib/system/libdispatch.dylib
# The source list and the flags follow upstream/libdispatch/libdispatch.xcodeproj (target libdispatch).
R=$(cd "$(dirname "$0")/.." && pwd); W=$(cd "$1" && pwd) || exit 1; OUT=$2
[ -n "$OUT" ] || { echo "usage: $0 HDRS OUT"; exit 1; }
U=$R/upstream/libdispatch
CC=${CC:-/usr/local/llvm21/bin/clang}; LD=${LD64:-/usr/local/llvm21/bin/ld64.lld}; NM=/usr/local/llvm21/bin/llvm-nm
I=$W/dyld-sdk/usr/include; C=$W/libcxx-cfg; L=$W/llvm-libcxx; RES=$($CC --print-resource-dir)/include
B=$OUT/obj; rm -rf $B; mkdir -p $B/inc/dispatch $B/inc/os $B/mig $OUT/usr/lib/system
cp $U/dispatch/*.h $U/private/*.h $B/inc/dispatch/
cp $U/os/*.h $B/inc/os/
# headers the open tree of dyld does not carry, from the same open sources
sh $R/tools/headers.sh $W $B/inc || exit 1

# the Mach interfaces (libdispatch.xcconfig: OTHER_MIGFLAGS = -novouchers)
for d in $U/src/protocol.defs $U/src/firehose/firehose.defs $U/src/firehose/firehose_reply.defs; do
	n=$(basename $d .defs)
	$CC -E -x c -undef -D__MIGCOM__ -D__x86_64__ --target=x86_64-apple-macosx14.0 -nostdinc -I$B/inc -I$U/src -I$I -I$W/xnu/osfmk $d | $W/build/mig/migcom -novouchers \
		-header $B/mig/$n.h -user $B/mig/${n}User.c -server $B/mig/${n}Server.c -sheader $B/mig/${n}Server.h || exit 1
done

# DISPATCH_SEND_ACTIVITY_IN_MSGV: the open sources ship "#error unhandled OS version check" here; macOS 13 and later use 1
COMMON="--target=x86_64-apple-macosx14.0 -nostdinc -isystem $C/avail -isystem $C -isystem $RES -isystem $B/inc -isystem $I
 -I$B/mig -I$U -I$U/private -I$U/src -include $C/dyld_prelude.h -include $R/src/pear_config.h -DHAVE_CONFIG_H=1 -DDYLD_EXCLAVEKIT_UNAVAILABLE= -DDYLD_DRIVERKIT_UNAVAILABLE= -ffreestanding -include stdatomic.h -I$U -DXNU_PLATFORM_MacOSX
 -D__DARWIN_NON_CANCELABLE=1 -DDISPATCH_USE_DTRACE=0 -DOS_ATOMIC_CONFIG_MEMORY_ORDER_DEPENDENCY=1 -DPRIVATE=1
 -DDISPATCH_SEND_ACTIVITY_IN_MSGV=1
 -fblocks -I$R/src/include -D__PTHREAD_EXPOSE_INTERNALS__ -fdollars-in-identifiers -fno-unwind-tables -fno-stack-protector -D_FORTIFY_SOURCE=0 -Os -w -Wno-incompatible-pointer-types -Wno-int-conversion"
# Objective-C: the object model of the OS_dispatch_* classes, manual retain/release, the ABI of macOS
OBJC="-fobjc-runtime=macosx-14.0 -fno-objc-arc"
# C++: libc++ headers of LLVM must come before the C headers
CXXI="-nostdinc++ -I$R/src/cxx -isystem $L/libcxx/include -isystem $L/libcxxabi/include"
FAIL=0
cc1() {	# source, object name, flags...
	s=$1; o=$B/$2.o; shift 2
	case $s in *.cpp) pre="-ffreestanding $CXXI -include stdatomic.h -include mach/sync_policy.h -include mach/mach_time_private.h -include sys/kdebug_private.h -include mach/mach_eventlink_types.h -include bank/bank_types.h -include sys/persona.h -include pthread/priority_private.h -include mach/mach_voucher.h";; *.mm) pre=;; *) pre="-ffreestanding -include stdatomic.h -include mach/sync_policy.h -include mach/mach_time_private.h -include sys/kdebug_private.h -include mach/mach_eventlink_types.h -include bank/bank_types.h -include sys/persona.h -include pthread/priority_private.h -include mach/mach_voucher.h";; esac
	$CC $pre $COMMON "$@" -c $s -o $o 2>$B/err && { rm -f $B/err; return; }
	echo "== $s"; grep -m8 'error:' $B/err; FAIL=1
}
for f in allocator apply benchmark data init io mach object once queue semaphore shims source time transform voucher workgroup eventlink; do
	case $f in workgroup) x="-include pear_work_interval.h";; voucher) x="-include $R/src/include/pear_voucher.h";; *) x=;; esac
	cc1 $U/src/$f.c $f $x -std=gnu11
done
for f in data object; do cc1 $U/src/$f.m ${f}_m $OBJC -std=gnu11; done
cc1 $R/src/client_callout.mm client_callout $OBJC -x objective-c++ -std=gnu++17 -fobjc-exceptions -fexceptions -funwind-tables
cc1 $U/src/block.cpp block -std=gnu++17 -fno-exceptions -fno-rtti
for f in event event_kevent workqueue; do cc1 $U/src/event/$f.c ev_$f -include $R/src/include/pear_event.h -std=gnu11; done
for f in lock yield; do cc1 $U/src/shims/$f.c shim_$f -std=gnu11; done
cc1 $U/src/firehose/firehose_buffer.c firehose_buffer -std=gnu11
for f in protocolUser protocolServer firehoseUser firehose_replyServer; do cc1 $B/mig/$f.c mig_$f -std=gnu11; done
for f in $(ls $R/src/*.c); do cc1 $f pear_$(basename $f .c) -std=gnu11; done
[ $FAIL = 0 ] || exit 1

# xcodeconfig/libdispatch.aliases: "symbol alias"; the exports are exactly Apple's (tools/libdispatch.exports)
ALIAS=$(awk '!/^#/ && NF==2 { printf "-alias %s %s ", $1, $2 }' $U/xcodeconfig/libdispatch.aliases)
# -order_file: each dispatch vtable must follow its ObjC class object (rdar://10640168 in object_internal.h)
# PEAR_LDEXTRA: e.g. "-upward_library $OUT/usr/lib/libobjc.A.dylib" (Apple's libdispatch loads libobjc: the autorelease pool calls are bound at load time)
# -undefined dynamic_lookup: libSystem, libobjc and the rest are bound at load time (the libraries that have them are not built in this order)
grep -v "^#" $R/tools/libdispatch.exports > $B/exports
$LD -arch x86_64 -platform_version macos 14.0 14.0 -dylib -install_name /usr/lib/system/libdispatch.dylib \
	-compatibility_version 1 -current_version 1542.160.2 -undefined dynamic_lookup $PEAR_LDEXTRA $ALIAS \
	-exported_symbols_list $B/exports -order_file $U/xcodeconfig/libdispatch.order -o $OUT/usr/lib/system/libdispatch.dylib $B/*.o || exit 1
echo "built: $OUT/usr/lib/system/libdispatch.dylib, $($NM -gU $OUT/usr/lib/system/libdispatch.dylib | wc -l | tr -d ' ') exports"
