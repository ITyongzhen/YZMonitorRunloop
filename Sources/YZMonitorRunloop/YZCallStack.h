#import <Foundation/Foundation.h>

/// Create on the main thread, then call sample from the monitor queue.
@interface YZCallStack : NSObject
- (NSString *)sample;
@end
