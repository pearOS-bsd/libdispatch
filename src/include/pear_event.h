/* SPDX-License-Identifier: BSD-2-Clause — declarations event_kevent.c gets from headers that are not in the tree */
#include <mach/mach.h>
#include <mach/host_priv.h>
#include <malloc_private.h>
kern_return_t host_get_special_port(host_priv_t, int, int, mach_port_t *);
