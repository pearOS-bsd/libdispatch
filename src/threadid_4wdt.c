/* SPDX-License-Identifier: BSD-2-Clause
 * dispatch_queue_get_threadid_4wdt (SPI of the watchdog) is exported by macOS 26.7's libdispatch (1542.160.2) and is not in the public sources.
 * Written from the behaviour of that build (disassembly): for a serial queue, the main queue or a workloop, the thread id of the thread that owns the drain
 * lock now; EINVAL for any other queue, ESRCH when nobody drains it (and *tid stays 0). */
#include "internal.h"

_Static_assert(DISPATCH_QUEUE_SERIAL_TYPE == 0x111 && DISPATCH_QUEUE_MAIN_TYPE == 0x60611 && DISPATCH_WORKLOOP_TYPE == 0x20012,
		"the queue types are the ones Apple's build compares with");

DISPATCH_EXPORT int dispatch_queue_get_threadid_4wdt(dispatch_queue_t dq, uint64_t *tid);

int
dispatch_queue_get_threadid_4wdt(dispatch_queue_t dq, uint64_t *tid)
{
	*tid = 0;
	switch (dx_type(dq)) {
	case DISPATCH_QUEUE_SERIAL_TYPE:
	case DISPATCH_QUEUE_MAIN_TYPE:
	case DISPATCH_WORKLOOP_TYPE:
		break;
	default:
		return EINVAL;
	}
	uint32_t owner = (uint32_t)os_atomic_load(&upcast(dq)._dl->dq_state, relaxed);
	if (owner < 4) return ESRCH;
	pthread_t thread = pthread_from_mach_thread_np(owner | 3);
	return thread ? pthread_threadid_np(thread, tid) : ESRCH;
}
