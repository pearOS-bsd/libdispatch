// SPDX-License-Identifier: BSD-2-Clause
// Behaviour of libdispatch that a program can see.  The output has no addresses, times or thread numbers, so the run against Apple's library and the run
// against ours must be byte for byte the same.  Built with the SDK on macOS; test/run-mac.sh runs it twice and diffs.
#include <dispatch/dispatch.h>
#include <os/object.h>
#include <os/workgroup.h>
#include <mach-o/dyld.h>
#include <mach/mach.h>
#include <pthread.h>
#include <signal.h>
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <errno.h>
#include <stdatomic.h>
#include <spawn.h>
#include <sys/socket.h>
#include <sys/wait.h>
#include <dlfcn.h>

#define CHECK(name, cond) printf("%-44s %s\n", name, (cond) ? "ok" : "FAIL")
#define SEC(n) dispatch_time(DISPATCH_TIME_NOW, (int64_t)(n) * NSEC_PER_SEC)
#define WAIT(s) (dispatch_semaphore_wait(s, SEC(5)) == 0)

static int once_count;
static void once_f(void *c) { (void)c; once_count++; }
static void apply_f(void *c, size_t i) { atomic_fetch_add((atomic_long *)c, (long)i); }

static void queues(void)
{
	dispatch_queue_t q = dispatch_queue_create("org.pearos.serial", DISPATCH_QUEUE_SERIAL);
	CHECK("label", strcmp(dispatch_queue_get_label(q), "org.pearos.serial") == 0);
	CHECK("global labels", !strcmp(dispatch_queue_get_label(dispatch_get_global_queue(0, 0)), "com.apple.root.default-qos"));
	printf("main label %s\n", dispatch_queue_get_label(dispatch_get_main_queue()));
	__block int order = 0, good = 1;
	for (int i = 0; i < 1000; i++) dispatch_async(q, ^{ if (order++ != i) good = 0; });
	dispatch_sync(q, ^{});
	CHECK("serial FIFO 1000", good && order == 1000);
	dispatch_queue_attr_t a = dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_CONCURRENT, QOS_CLASS_UTILITY, -3);
	dispatch_queue_t c = dispatch_queue_create_with_target("org.pearos.conc", a, dispatch_get_global_queue(0, 0));
	int rel = 0; qos_class_t qc = dispatch_queue_get_qos_class(c, &rel);
	CHECK("qos of a queue", qc == QOS_CLASS_UTILITY && rel == -3);
	__block atomic_int n = 0; __block int at_barrier = -1;
	for (int i = 0; i < 200; i++) dispatch_async(c, ^{ atomic_fetch_add(&n, 1); });
	dispatch_barrier_async(c, ^{ at_barrier = atomic_load(&n); });
	for (int i = 0; i < 200; i++) dispatch_async(c, ^{ atomic_fetch_add(&n, 1); });
	dispatch_barrier_sync(c, ^{});
	CHECK("barrier sees what came before", at_barrier == 200 && n == 400);
	static char key;
	dispatch_queue_set_specific(q, &key, (void *)42, NULL);
	dispatch_queue_t child = dispatch_queue_create("org.pearos.child", NULL);
	dispatch_set_target_queue(child, q);
	__block long spec = 0;
	dispatch_sync(child, ^{ spec = (long)dispatch_get_specific(&key); dispatch_assert_queue(q); dispatch_assert_queue(child); dispatch_assert_queue_not(c); });
	CHECK("specific through the target queue", spec == 42);
	static dispatch_once_t once;
	for (int i = 0; i < 3; i++) dispatch_once_f(&once, NULL, once_f);
	CHECK("once", once_count == 1);
	atomic_long sum = 0;
	dispatch_apply_f(1000, DISPATCH_APPLY_AUTO, &sum, apply_f);
	CHECK("apply", sum == 499500);
	__block int nested = 0;
	dispatch_async_and_wait(q, ^{ nested = 1; });
	CHECK("async_and_wait", nested == 1);
	dispatch_workloop_t wl = dispatch_workloop_create("org.pearos.workloop");
	dispatch_semaphore_t s = dispatch_semaphore_create(0);
	dispatch_async(wl, ^{ dispatch_assert_queue(wl); dispatch_semaphore_signal(s); });
	CHECK("workloop", WAIT(s));
	// not in the SDK's stub library: looked up by name
	int (*threadid_4wdt)(dispatch_queue_t, uint64_t *) = (int (*)(dispatch_queue_t, uint64_t *))dlsym(RTLD_DEFAULT, "dispatch_queue_get_threadid_4wdt");
	printf("threadid_4wdt exported %d\n", threadid_4wdt != NULL);
	if (threadid_4wdt) {
		__block int r = -1; __block uint64_t tid = 0, self = 1;
		dispatch_sync(q, ^{ pthread_threadid_np(NULL, &self); r = threadid_4wdt(q, &tid); });
		printf("threadid_4wdt draining %d same=%d\n", r, tid == self);
		r = threadid_4wdt(q, &tid); printf("threadid_4wdt idle %d %llu\n", r, tid);
		r = threadid_4wdt(c, &tid); printf("threadid_4wdt concurrent %d\n", r);
	}
}

static void groups_blocks(void)
{
	dispatch_group_t g = dispatch_group_create();
	dispatch_queue_t q = dispatch_get_global_queue(QOS_CLASS_DEFAULT, 0);
	__block atomic_int n = 0;
	for (int i = 0; i < 64; i++) dispatch_group_async(g, q, ^{ usleep(100); atomic_fetch_add(&n, 1); });
	dispatch_semaphore_t s = dispatch_semaphore_create(0);
	dispatch_group_notify(g, q, ^{ if (n == 64) dispatch_semaphore_signal(s); });
	CHECK("group wait", dispatch_group_wait(g, SEC(5)) == 0 && n == 64);
	CHECK("group notify", WAIT(s));
	CHECK("semaphore timeout", dispatch_semaphore_wait(s, DISPATCH_TIME_NOW) != 0);
	__block int ran = 0;
	dispatch_block_t b = dispatch_block_create(0, ^{ ran++; });
	dispatch_block_cancel(b); b();
	CHECK("block cancel", ran == 0 && dispatch_block_testcancel(b));
	dispatch_block_t b2 = dispatch_block_create_with_qos_class(0, QOS_CLASS_USER_INITIATED, 0, ^{ ran++; });
	dispatch_block_notify(b2, q, ^{ dispatch_semaphore_signal(s); });
	dispatch_async(q, b2);
	CHECK("block wait and notify", dispatch_block_wait(b2, SEC(5)) == 0 && ran == 1 && WAIT(s));
	dispatch_queue_t idle = dispatch_queue_create("org.pearos.idle", dispatch_queue_attr_make_initially_inactive(DISPATCH_QUEUE_SERIAL));
	__block int started = 0;
	dispatch_async(idle, ^{ started = 1; dispatch_semaphore_signal(s); });
	usleep(20000);
	int before = started;
	dispatch_activate(idle);
	CHECK("initially inactive, then activate", !before && WAIT(s) && started);
	dispatch_suspend(idle);
	__block int after_suspend = 0;
	dispatch_async(idle, ^{ after_suspend = 1; dispatch_semaphore_signal(s); });
	usleep(20000);
	int held = !after_suspend;
	dispatch_resume(idle);
	CHECK("suspend and resume", held && WAIT(s));
	uint64_t t0 = clock_gettime_nsec_np(CLOCK_UPTIME_RAW);
	dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 50 * NSEC_PER_MSEC), q, ^{ dispatch_semaphore_signal(s); });
	CHECK("after 50ms", WAIT(s) && clock_gettime_nsec_np(CLOCK_UPTIME_RAW) - t0 >= 50 * NSEC_PER_MSEC);
}

static void sources(void)
{
	dispatch_queue_t q = dispatch_queue_create("org.pearos.sources", NULL);
	dispatch_semaphore_t s = dispatch_semaphore_create(0), c = dispatch_semaphore_create(0);
	__block int ticks = 0;
	dispatch_source_t t = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, q);
	dispatch_source_set_timer(t, DISPATCH_TIME_NOW, 5 * NSEC_PER_MSEC, 0);
	dispatch_source_set_event_handler(t, ^{ if (++ticks == 5) { dispatch_source_cancel(t); dispatch_semaphore_signal(s); } });
	dispatch_source_set_cancel_handler(t, ^{ dispatch_semaphore_signal(c); });
	dispatch_resume(t);
	CHECK("timer source, 5 ticks, cancel handler", WAIT(s) && WAIT(c) && ticks == 5 && dispatch_source_testcancel(t));

	static int p[2]; pipe(p);
	static char buf[16]; __block unsigned long avail = 0;
	dispatch_source_t r = dispatch_source_create(DISPATCH_SOURCE_TYPE_READ, p[0], 0, q);
	dispatch_source_set_event_handler(r, ^{ avail = dispatch_source_get_data(r); read(p[0], buf, sizeof buf); dispatch_source_cancel(r); dispatch_semaphore_signal(s); });
	dispatch_resume(r);
	write(p[1], "pear", 4);
	CHECK("read source", WAIT(s) && avail == 4 && !strcmp(buf, "pear"));

	signal(SIGUSR1, SIG_IGN);
	dispatch_source_t sg = dispatch_source_create(DISPATCH_SOURCE_TYPE_SIGNAL, SIGUSR1, 0, q);
	dispatch_source_set_event_handler(sg, ^{ dispatch_source_cancel(sg); dispatch_semaphore_signal(s); });
	dispatch_source_set_registration_handler(sg, ^{ kill(getpid(), SIGUSR1); });
	dispatch_resume(sg);
	CHECK("signal source", WAIT(s));

	pid_t pid; char *argv[] = { "/bin/sleep", "0.2", NULL };
	posix_spawn(&pid, argv[0], NULL, NULL, argv, NULL);
	__block unsigned long pflags = 0;
	dispatch_source_t ps = dispatch_source_create(DISPATCH_SOURCE_TYPE_PROC, pid, DISPATCH_PROC_EXIT, q);
	dispatch_source_set_event_handler(ps, ^{ pflags = dispatch_source_get_data(ps); dispatch_source_cancel(ps); dispatch_semaphore_signal(s); });
	dispatch_resume(ps);
	CHECK("process exit source", WAIT(s) && (pflags & DISPATCH_PROC_EXIT));
	waitpid(pid, NULL, 0);

	static char path[] = "/tmp/dispatch_test.XXXXXX"; int fd = mkstemp(path);
	__block unsigned long vflags = 0;
	dispatch_source_t vn = dispatch_source_create(DISPATCH_SOURCE_TYPE_VNODE, fd, DISPATCH_VNODE_DELETE | DISPATCH_VNODE_WRITE, q);
	dispatch_source_set_event_handler(vn, ^{ vflags |= dispatch_source_get_data(vn); if (vflags & DISPATCH_VNODE_DELETE) { dispatch_source_cancel(vn); dispatch_semaphore_signal(s); } });
	dispatch_source_set_registration_handler(vn, ^{ write(fd, "x", 1); unlink(path); });
	dispatch_resume(vn);
	CHECK("vnode source", WAIT(s) && (vflags & DISPATCH_VNODE_DELETE));

	__block unsigned long total = 0;
	dispatch_source_t u = dispatch_source_create(DISPATCH_SOURCE_TYPE_DATA_ADD, 0, 0, q);
	dispatch_source_set_event_handler(u, ^{ total += dispatch_source_get_data(u); if (total == 100) dispatch_semaphore_signal(s); });
	dispatch_resume(u);
	for (int i = 0; i < 100; i++) dispatch_source_merge_data(u, 1);
	CHECK("data add source", WAIT(s));

	int sp[2]; socketpair(AF_UNIX, SOCK_STREAM, 0, sp);
	dispatch_source_t w = dispatch_source_create(DISPATCH_SOURCE_TYPE_WRITE, sp[0], 0, q);
	dispatch_source_set_event_handler(w, ^{ dispatch_source_cancel(w); dispatch_semaphore_signal(s); });
	dispatch_resume(w);
	CHECK("write source", WAIT(s));

	mach_port_t port; mach_port_allocate(mach_task_self(), MACH_PORT_RIGHT_RECEIVE, &port);
	mach_port_insert_right(mach_task_self(), port, port, MACH_MSG_TYPE_MAKE_SEND);
	__block int got = 0;
	dispatch_source_t m = dispatch_source_create(DISPATCH_SOURCE_TYPE_MACH_RECV, port, 0, q);
	dispatch_source_set_event_handler(m, ^{
		struct { mach_msg_header_t h; char pad[64]; } msg;
		if (mach_msg(&msg.h, MACH_RCV_MSG, 0, sizeof msg, port, 0, 0) == 0) got = msg.h.msgh_id;
		dispatch_source_cancel(m); dispatch_semaphore_signal(s);
	});
	dispatch_resume(m);
	mach_msg_header_t h = { .msgh_bits = MACH_MSGH_BITS(MACH_MSG_TYPE_COPY_SEND, 0), .msgh_size = sizeof h, .msgh_remote_port = port, .msgh_id = 777 };
	mach_msg_send(&h);
	CHECK("mach receive source", WAIT(s) && got == 777);
}

static void data_io(void)
{
	dispatch_queue_t q = dispatch_get_global_queue(0, 0);
	dispatch_semaphore_t s = dispatch_semaphore_create(0);
	dispatch_data_t a = dispatch_data_create("Hello, ", 7, q, DISPATCH_DATA_DESTRUCTOR_DEFAULT);
	dispatch_data_t b = dispatch_data_create("world", 5, q, DISPATCH_DATA_DESTRUCTOR_DEFAULT);
	dispatch_data_t ab = dispatch_data_create_concat(a, b);
	const void *p; size_t n;
	dispatch_data_t map = dispatch_data_create_map(ab, &p, &n);
	CHECK("data concat and map", dispatch_data_get_size(ab) == 12 && n == 12 && !memcmp(p, "Hello, world", 12));
	__block int regions = 0;
	dispatch_data_apply(ab, ^bool(dispatch_data_t r, size_t off, const void *buf, size_t len) { (void)r; (void)buf; regions++; printf("region %zu %zu\n", off, len); return true; });
	CHECK("data regions", regions == 2);
	dispatch_data_t sub = dispatch_data_create_subrange(ab, 3, 6); (void)map;
	CHECK("data subrange", dispatch_data_get_size(sub) == 6);

	static char path[] = "/tmp/dispatch_io.XXXXXX"; int fd = mkstemp(path);
	dispatch_io_t io = dispatch_io_create(DISPATCH_IO_STREAM, fd, q, ^(int e) { (void)e; });
	dispatch_io_write(io, 0, ab, q, ^(bool done, dispatch_data_t d, int err) { (void)d; (void)err; if (done) dispatch_semaphore_signal(s); });
	CHECK("io write", WAIT(s));
	int rfd = open(path, O_RDONLY);
	__block size_t got = 0; __block int err = -1;
	dispatch_read(rfd, 100, q, ^(dispatch_data_t d, int e) { got = dispatch_data_get_size(d); err = e; dispatch_semaphore_signal(s); });
	CHECK("dispatch_read", WAIT(s) && got == 12 && err == 0);
	dispatch_io_t pio = dispatch_io_create_with_path(DISPATCH_IO_RANDOM, path, O_RDONLY, 0, q, ^(int e) { (void)e; });
	__block size_t part = 0;
	dispatch_io_read(pio, 7, 5, q, ^(bool done, dispatch_data_t d, int e) { (void)e; if (d) part += dispatch_data_get_size(d); if (done) dispatch_semaphore_signal(s); });
	CHECK("io random read by path", WAIT(s) && part == 5);
	dispatch_io_close(io, 0); dispatch_io_close(pio, 0); unlink(path);
}

static void objects(void)
{
	dispatch_queue_t q = dispatch_queue_create("org.pearos.ctx", NULL);
	static dispatch_semaphore_t done; done = dispatch_semaphore_create(0);
	dispatch_set_context(q, (void *)7);
	CHECK("context", dispatch_get_context(q) == (void *)7);
	dispatch_set_finalizer_f(q, (dispatch_function_t)(void (*)(void *))dispatch_semaphore_signal);
	dispatch_set_context(q, (void *)done);
	dispatch_retain(q); dispatch_release(q); dispatch_release(q);
	CHECK("finalizer on last release", WAIT(done));
	os_workgroup_attr_s attr = OS_WORKGROUP_ATTR_INITIALIZER_DEFAULT;
	os_workgroup_parallel_t wg = os_workgroup_parallel_create("org.pearos.wg", &attr);
	os_workgroup_join_token_s token;
	CHECK("parallel workgroup", wg && os_workgroup_max_parallel_threads(wg, NULL) > 0);
	if (wg) { int r = os_workgroup_join(wg, &token); printf("join %d\n", r); if (!r) os_workgroup_leave(wg, &token); os_release(wg); }
}

int main(void)
{
	setvbuf(stdout, NULL, _IONBF, 0);
	// which libdispatch is this process running?  (stderr: it differs between the two runs on purpose)
	Dl_info info;
	if (dladdr((void *)dispatch_async, &info)) fprintf(stderr, "dispatch_async is in %s\n", info.dli_fname);
	queues(); groups_blocks(); sources(); data_io(); objects();
	dispatch_async(dispatch_get_main_queue(), ^{ CHECK("main queue under dispatch_main", pthread_main_np() == 0 || pthread_main_np() == 1); puts("done"); exit(0); });
	dispatch_after(SEC(10), dispatch_get_global_queue(0, 0), ^{ puts("main queue never ran"); exit(1); });
	dispatch_main();
}
