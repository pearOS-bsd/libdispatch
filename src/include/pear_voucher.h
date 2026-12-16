/* SPDX-License-Identifier: BSD-2-Clause — a libsystem_kernel call (xnu libsyscall/mach/mach_port.c) that no header of the tree declares */
#include <mach/mach.h>
#include <mach/mach_voucher_types.h>
kern_return_t mach_voucher_extract_attr_recipe(ipc_voucher_t, mach_voucher_attr_key_t, mach_voucher_attr_raw_recipe_t, mach_msg_type_number_t *);
