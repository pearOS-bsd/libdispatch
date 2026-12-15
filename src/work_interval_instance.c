/* SPDX-License-Identifier: BSD-2-Clause — see src/include/pear_work_interval.h */
#include <stdlib.h>
#include <string.h>
#include <errno.h>
#include <pear_work_interval.h>

#define HIDDEN __attribute__((visibility("hidden")))

struct work_interval_instance { work_interval_t wi; uint64_t start, deadline, finish; };

HIDDEN work_interval_instance_t work_interval_instance_alloc(work_interval_t wi)
{
	work_interval_instance_t i = calloc(1, sizeof *i);
	if (i) i->wi = wi;
	return i;
}
HIDDEN void work_interval_instance_free(work_interval_instance_t i) { free(i); }
HIDDEN void work_interval_instance_clear(work_interval_instance_t i) { i->start = i->deadline = i->finish = 0; }
HIDDEN void work_interval_instance_set_start(work_interval_instance_t i, uint64_t v) { i->start = v; }
HIDDEN void work_interval_instance_set_deadline(work_interval_instance_t i, uint64_t v) { i->deadline = v; }
HIDDEN void work_interval_instance_set_finish(work_interval_instance_t i, uint64_t v) { i->finish = v; }
/* the kernel's hint about the amount of work: not passed on */
HIDDEN void work_interval_instance_set_complexity(work_interval_instance_t i, uint64_t v) { (void)i; (void)v; }

/* the kernel is told the start and the deadline; a failure is reported as workgroup.c expects it (non-zero, errno) */
static int notify(work_interval_instance_t i, uint64_t finish)
{
	return i->wi ? work_interval_notify(i->wi, i->start, finish ? finish : i->deadline, i->deadline, 0, 0) : 0;
}
HIDDEN int work_interval_instance_start(work_interval_instance_t i) { return notify(i, 0); }
HIDDEN int work_interval_instance_update(work_interval_instance_t i) { return notify(i, 0); }
HIDDEN int work_interval_instance_finish(work_interval_instance_t i) { return notify(i, i->finish); }
HIDDEN int work_interval_instance_get_telemetry_data(work_interval_instance_t i, struct work_interval_data *d, size_t size)
{
	(void)i;
	memset(d, 0, size < sizeof *d ? size : sizeof *d);
	errno = ENOTSUP;
	return -1;
}
