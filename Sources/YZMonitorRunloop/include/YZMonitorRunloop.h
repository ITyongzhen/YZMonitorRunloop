#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Detects a long main run loop phase. Configure, start and stop on the main thread.
@interface YZMonitorRunloop : NSObject
+ (instancetype)sharedInstance NS_SWIFT_NAME(shared());

/// Sampling interval in milliseconds. Default 50, minimum 20.
@property (nonatomic) int limitMillisecond;

/// Number of consecutive intervals without progress. Default and minimum 1.
@property (nonatomic) int standstillCount;

/// Most recent stack sample, or nil until a stall has been detected.
@property (atomic, copy, readonly, nullable) NSString *lastStack;

/// Called once per stall on a background serial queue. Dispatch UI work to main.
@property (atomic, copy, nullable) void (^callbackWhenStandStill)(void);

/// Starts observing common modes. Repeated calls are safe.
- (void)startMonitor;

/// Cancels pending samples. A callback already executing may finish.
- (void)endMonitor;
@end

NS_ASSUME_NONNULL_END
