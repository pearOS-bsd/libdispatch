// SPDX-License-Identifier: BSD-2-Clause
// Apple's own frameworks on top of libdispatch: the CFRunLoop drains the main queue, NSOperationQueue, NSTask/NSFileHandle, URL loading of a file,
// NSData over dispatch_data.  Same output required with Apple's library and with ours (test/run-mac.sh).
#import <Foundation/Foundation.h>
#include <dlfcn.h>
#include <objc/runtime.h>
#define CHECK(name, cond) printf("%-44s %s\n", name, (cond) ? "ok" : "FAIL")

static BOOL spin(BOOL (^until)(void))
{
	NSDate *end = [NSDate dateWithTimeIntervalSinceNow:5];
	while (!until() && end.timeIntervalSinceNow > 0) [NSRunLoop.currentRunLoop runMode:NSDefaultRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.01]];
	return until();
}

int main(void)
{
	@autoreleasepool {
		setvbuf(stdout, NULL, _IONBF, 0);
		Dl_info info;
		if (dladdr((void *)dispatch_async, &info)) fprintf(stderr, "dispatch_async is in %s\n", info.dli_fname);
		__block BOOL main_ran = NO;
		dispatch_async(dispatch_get_main_queue(), ^{ main_ran = NSThread.isMainThread; });
		CHECK("CFRunLoop drains the main queue", spin(^{ return main_ran; }));
		NSOperationQueue *oq = [NSOperationQueue new];
		oq.maxConcurrentOperationCount = 4;
		__block long sum = 0; NSLock *l = [NSLock new];
		for (int i = 0; i < 100; i++) [oq addOperationWithBlock:^{ [l lock]; sum += i; [l unlock]; }];
		[oq waitUntilAllOperationsAreFinished];
		CHECK("NSOperationQueue", sum == 4950);
		__block BOOL back = NO;
		[oq addOperationWithBlock:^{ [NSOperationQueue.mainQueue addOperationWithBlock:^{ back = YES; }]; }];
		CHECK("back to NSOperationQueue.mainQueue", spin(^{ return back; }));
		__block BOOL fired = NO;
		[NSTimer scheduledTimerWithTimeInterval:0.02 repeats:NO block:^(NSTimer *t) { fired = YES; }];
		CHECK("NSTimer", spin(^{ return fired; }));
		NSTask *task = [NSTask new]; NSPipe *pipe = [NSPipe pipe];
		task.executableURL = [NSURL fileURLWithPath:@"/bin/echo"]; task.arguments = @[ @"pear" ]; task.standardOutput = pipe;
		__block BOOL ended = NO; task.terminationHandler = ^(NSTask *t) { ended = YES; };
		[task launchAndReturnError:NULL];
		NSString *out = [[NSString alloc] initWithData:[pipe.fileHandleForReading readDataToEndOfFile] encoding:NSUTF8StringEncoding];
		CHECK("NSTask with terminationHandler", spin(^{ return ended; }) && [out isEqualToString:@"pear\n"]);
		dispatch_data_t d = dispatch_data_create("pear", 4, nil, DISPATCH_DATA_DESTRUCTOR_DEFAULT);
		NSData *nd = (NSData *)d;
		CHECK("dispatch_data is an NSData", [nd isKindOfClass:NSData.class] && nd.length == 4 && !memcmp(nd.bytes, "pear", 4));
		dispatch_queue_t q = dispatch_queue_create("org.pearos.objc", NULL);
		NSMutableArray *a = [NSMutableArray new];
		[a addObject:(id)q];
		CHECK("a queue is an NSObject", [a containsObject:(id)q] && [(id)q conformsToProtocol:@protocol(NSObject)]);
		printf("class %s superclass %s\n", class_getName(object_getClass((id)q)), class_getName(class_getSuperclass(object_getClass((id)q))));
		NSString *desc = [(id)q description];
		CHECK("description", [desc hasPrefix:@"<OS_dispatch_queue_serial: org.pearos.objc"]);
		NSURL *u = [NSURL fileURLWithPath:@"/etc/shells"];
		__block NSInteger len = -1;
		[[NSURLSession.sharedSession dataTaskWithURL:u completionHandler:^(NSData *data, NSURLResponse *r, NSError *e) { len = data.length; }] resume];
		CHECK("NSURLSession of a file", spin(^{ return (BOOL)(len > 0); }));
		puts("done");
	}
	return 0;
}
