/* SPDX-License-Identifier: BSD-2-Clause
 * The work_interval "instance" calls that workgroup.c uses.  xnu's open libsyscall has the work_interval_t calls but not these; ours are in
 * src/work_interval_instance.c on top of work_interval_notify. */
#ifndef PEAR_WORK_INTERVAL_H
#define PEAR_WORK_INTERVAL_H
#include <stdint.h>
#include <stddef.h>
#include <sys/work_interval.h>
struct work_interval_data {
	uint64_t wid_external_wakeups, wid_total_wakeups, wid_cycles, wid_instructions, wid_user_time_mach, wid_system_time_mach;
};
work_interval_instance_t work_interval_instance_alloc(work_interval_t wi);
void work_interval_instance_free(work_interval_instance_t wii);
void work_interval_instance_clear(work_interval_instance_t wii);
void work_interval_instance_set_start(work_interval_instance_t wii, uint64_t start);
void work_interval_instance_set_deadline(work_interval_instance_t wii, uint64_t deadline);
void work_interval_instance_set_finish(work_interval_instance_t wii, uint64_t finish);
void work_interval_instance_set_complexity(work_interval_instance_t wii, uint64_t complexity);
int work_interval_instance_start(work_interval_instance_t wii);
int work_interval_instance_update(work_interval_instance_t wii);
int work_interval_instance_finish(work_interval_instance_t wii);
int work_interval_instance_get_telemetry_data(work_interval_instance_t wii, struct work_interval_data *data, size_t size);
#endif
