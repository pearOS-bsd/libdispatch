// SPDX-License-Identifier: BSD-2-Clause
// For block.cpp (the only C++ file that needs the shared headers).  Those headers include <stdatomic.h> and <atomic>; LLVM 21's libc++ refuses the pair
// before C++23, and in C++20 std::atomic deletes the default constructor of the unions in firehose's headers.  So: C++17, and this <stdatomic.h> is <atomic>
// with the C names, which is what C++23 specifies.
#pragma once
#include <atomic>
using std::atomic_bool; using std::atomic_char; using std::atomic_int; using std::atomic_uint; using std::atomic_long; using std::atomic_ulong;
using std::atomic_llong; using std::atomic_ullong; using std::atomic_uintptr_t; using std::atomic_size_t;
using std::memory_order;
using std::memory_order_relaxed; using std::memory_order_consume; using std::memory_order_acquire;
using std::memory_order_release; using std::memory_order_acq_rel; using std::memory_order_seq_cst;
using std::atomic_load; using std::atomic_load_explicit; using std::atomic_store; using std::atomic_store_explicit;
using std::atomic_exchange; using std::atomic_exchange_explicit;
using std::atomic_compare_exchange_strong; using std::atomic_compare_exchange_strong_explicit;
using std::atomic_compare_exchange_weak; using std::atomic_compare_exchange_weak_explicit;
using std::atomic_fetch_add; using std::atomic_fetch_add_explicit; using std::atomic_fetch_sub; using std::atomic_fetch_sub_explicit;
using std::atomic_fetch_or; using std::atomic_fetch_or_explicit; using std::atomic_fetch_and; using std::atomic_fetch_and_explicit;
using std::atomic_fetch_xor; using std::atomic_fetch_xor_explicit;
using std::atomic_thread_fence; using std::atomic_signal_fence;
