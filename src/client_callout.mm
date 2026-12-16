/*
 * Copyright (c) 2011-2014 Apple Inc. All rights reserved.
 *
 * @APPLE_APACHE_LICENSE_HEADER_START@
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *     http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 *
 * @APPLE_APACHE_LICENSE_HEADER_END@
 */

// Modified for pearOS: built from src/ with only the types it uses in place of "internal.h" (which does not compile as C++ with LLVM 21's libc++:
// std::atomic deletes the default constructor of unions in the shared headers).  The functions are unchanged.

#include <stddef.h>
#include <mach/error.h>

typedef void (*dispatch_function_t)(void *);
typedef unsigned long dispatch_mach_reason_t;
typedef struct dispatch_mach_msg_s *dispatch_mach_msg_t;
typedef void (*dispatch_mach_async_reply_callback_t)(void *, dispatch_mach_reason_t, dispatch_mach_msg_t);
typedef void (*dispatch_mach_handler_function_t)(void *, dispatch_mach_reason_t, dispatch_mach_msg_t, mach_error_t);
typedef void (*dispatch_apply_attr_function_t)(void *, size_t, size_t);

#define NOTHROW __attribute__((nothrow, visibility("hidden")))
extern "C" NOTHROW void _dispatch_client_callout(void *, dispatch_function_t);
extern "C" NOTHROW void _dispatch_client_callout2(void *, size_t, void (*)(void *, size_t));
extern "C" NOTHROW void _dispatch_client_callout3(void *, dispatch_mach_reason_t, dispatch_mach_msg_t, dispatch_mach_async_reply_callback_t);
extern "C" NOTHROW void _dispatch_client_callout4(void *, dispatch_mach_reason_t, dispatch_mach_msg_t, mach_error_t, dispatch_mach_handler_function_t);
extern "C" NOTHROW void _dispatch_client_callout3_a(void *, size_t, size_t, dispatch_apply_attr_function_t);

#include <unwind.h>

extern "C" _Unwind_Reason_Code
__dispatch_noexcept_personality(int, _Unwind_Action, uint64_t,
		struct _Unwind_Exception *, struct _Unwind_Context *);

extern "C" __attribute__((used)) _Unwind_Reason_Code
__dispatch_noexcept_personality(int version, _Unwind_Action action,
		uint64_t exceptionClass, struct _Unwind_Exception *exceptionObject,
		struct _Unwind_Context *context)
{
	(void)version;
	(void)action;
	(void)exceptionClass;
	(void)exceptionObject;
	(void)context;
	return _URC_FATAL_PHASE1_ERROR;
}

// The .cfi_personality directive is used to control the personality routine
// (used for exception handling) encoded in the CFI (Call Frame Information).
// We use that directive to override the normal personality routine with one
// that always reports an error, leading the Phase 1 of unwinding to abort the
// program.
//
// The encoding we use here is 155, which is 'indirect pcrel sdata4'
// (DW_EH_PE_indirect | DW_EH_PE_pcrel | DW_EH_PE_sdata4). This is known to
// work for x86_64 and arm64.
#define OVERRIDE_PERSONALITY_ASSEMBLY() \
	__asm__(".cfi_personality 155, ___dispatch_noexcept_personality")

extern "C" void
_dispatch_client_callout(void *ctxt, dispatch_function_t f)
{
	OVERRIDE_PERSONALITY_ASSEMBLY();
	f(ctxt);
	__asm__ __volatile__("");  // prevent tailcall
}

extern "C" void
_dispatch_client_callout2(void *ctxt, size_t i, void (*f)(void *, size_t))
{
	OVERRIDE_PERSONALITY_ASSEMBLY();
	f(ctxt, i);
	__asm__ __volatile__("");  // prevent tailcall
}

extern "C" void
_dispatch_client_callout3(void *ctxt, dispatch_mach_reason_t reason,
		dispatch_mach_msg_t dmsg, dispatch_mach_async_reply_callback_t f)
{
	OVERRIDE_PERSONALITY_ASSEMBLY();
	f(ctxt, reason, dmsg);
	__asm__ __volatile__("");  // prevent tailcall
}

extern "C" void
_dispatch_client_callout4(void *ctxt, dispatch_mach_reason_t reason,
		dispatch_mach_msg_t dmsg, mach_error_t error,
		dispatch_mach_handler_function_t f)
{
	OVERRIDE_PERSONALITY_ASSEMBLY();
	f(ctxt, reason, dmsg, error);
	__asm__ __volatile__("");  // prevent tailcall
}

extern "C" void
_dispatch_client_callout3_a(void *ctxt, size_t i, size_t w,
		dispatch_apply_attr_function_t f)
{
	OVERRIDE_PERSONALITY_ASSEMBLY();
	f(ctxt, i, w);
	__asm__ __volatile__("");  // prevent tailcall
}

