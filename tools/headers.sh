#!/bin/sh
# SPDX-License-Identifier: BSD-2-Clause
# headers.sh HDRS DIR: headers libdispatch needs on top of dyld's header tree, from the same open sources
W=$1; D=$2; mkdir -p $D/pthread $D/mach $D/sys
cp $W/libpthread/private/pthread/*.h $D/pthread/
# the tree's mach/notify.h is MIG output; libdispatch wants xnu's hand-written one (protocol.h defines the message types itself)
cp $W/xnu/osfmk/mach/notify.h $D/mach/
mkdir -p $D/firehose; cp $W/xnu/libkern/firehose/*.h $D/firehose/
cp $W/libpthread/private/sys/*.h $D/sys/
cp $W/xnu/libsyscall/os/tsd.h $D/os/
# pthread_machdep.h is not open: what libdispatch takes from it is in libpthread's tsd_private.h
echo '#include <pthread/tsd_private.h>' > $D/pthread_machdep.h
# the Mach headers of the kernel's version (the tree's are older)
cp $W/xnu/osfmk/mach/message.h $W/xnu/osfmk/mach/mach_time_private.h $W/xnu/osfmk/mach/sync_policy.h $D/mach/
cp $W/xnu/libsyscall/wrappers/libproc/libproc*.h $D/
cp $W/xnu/osfmk/mach/mach_eventlink_types.h $D/mach/
cp $W/xnu/bsd/sys/kdebug*.h $D/sys/
mkdir -p $D/voucher; cp $W/xnu/osfmk/voucher/*.h $D/voucher/
cp $W/libplatform/private/os/*.h $D/os/
cp $W/xnu/bsd/pthread/priority_private.h $D/pthread/
cp $W/Libc/os/assumes.h $D/os/
mkdir -p $D/bank; cp $W/xnu/osfmk/bank/bank_types.h $D/bank/
cp $W/xnu/bsd/sys/persona.h $D/sys/
cp $W/libmalloc/private/*.h $D/
