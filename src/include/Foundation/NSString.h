/* SPDX-License-Identifier: BSD-2-Clause
 * What libdispatch's object.m and data.m use of Foundation: the classes are looked up at run time (objc_lookUpClass), so declarations are enough and
 * nothing links Foundation, as on the Mac. */
#import <objc/NSObject.h>
#include <objc/runtime.h>
#ifndef PEAR_DISPATCH_NSSTRING_H
#define PEAR_DISPATCH_NSSTRING_H
typedef struct _NSZone NSZone;
typedef struct _NSRange { NSUInteger location, length; } NSRange;
static inline NSRange NSMakeRange(NSUInteger loc, NSUInteger len) { NSRange r = { loc, len }; return r; }
typedef NSUInteger NSStringEncoding;
enum { NSUTF8StringEncoding = 4 };
typedef NSUInteger NSStringEncodingConversionOptions;
#ifndef NS_RETURNS_INNER_POINTER
#define NS_RETURNS_INNER_POINTER __attribute__((objc_returns_inner_pointer))
#endif
@interface NSString : NSObject
+ (instancetype)stringWithUTF8String:(const char *)s;
+ (instancetype)stringWithFormat:(NSString *)format, ...;
- (NSUInteger)length;
- (BOOL)getBytes:(void *)buffer maxLength:(NSUInteger)max usedLength:(NSUInteger *)used encoding:(NSStringEncoding)encoding
	options:(NSStringEncodingConversionOptions)options range:(NSRange)range remainingRange:(NSRange *)left;
@end
#endif
