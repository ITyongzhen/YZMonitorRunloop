#import "YZMonitorRunloop.h"
#import "YZCallStack.h"
#import "YZLogFile.h"
#import <time.h>

@interface YZMonitorRunloop ()
@property (atomic, copy, readwrite, nullable) NSString *lastStack;
@end

@implementation YZMonitorRunloop {
    CFRunLoopObserverRef _observer;
    dispatch_queue_t _queue;
    dispatch_source_t _timer;
    uint64_t _deadline;
}

+ (instancetype)sharedInstance {
    static YZMonitorRunloop *monitor;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        monitor = [[YZMonitorRunloop alloc] init];
    });
    return monitor;
}

- (instancetype)init {
    if ((self = [super init])) {
        _limitMillisecond = 50;
        _standstillCount = 1;
        _queue = dispatch_queue_create("com.ityongzhen.runloop.sampling", DISPATCH_QUEUE_SERIAL);
    }
    return self;
}

- (void)setLimitMillisecond:(int)value {
    _limitMillisecond = MAX(20, value);
}

- (void)setStandstillCount:(int)value {
    _standstillCount = MAX(1, value);
}

- (void)startMonitor {
    NSAssert(NSThread.isMainThread, @"Start on the main thread");
    if (_observer) return;

    YZCallStack *sampler = [YZCallStack new];
    dispatch_source_t timer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, _queue);
    __weak typeof(self) weakSelf = self;
    __weak dispatch_source_t weakTimer = timer;
    dispatch_source_set_event_handler(timer, ^{
        @autoreleasepool {
            [weakSelf timerFired:weakTimer sampler:sampler];
        }
    });
    @synchronized (self) {
        _timer = timer;
    }
    dispatch_resume(timer);

    _observer = CFRunLoopObserverCreateWithHandler(NULL, kCFRunLoopAllActivities, true, 0,
        ^(CFRunLoopObserverRef observer, CFRunLoopActivity activity) {
            [weakSelf observeActivity:activity];
        });
    CFRunLoopAddObserver(CFRunLoopGetMain(), _observer, kCFRunLoopCommonModes);
}

- (void)observeActivity:(CFRunLoopActivity)activity {
    @synchronized (self) {
        if (!_timer) return;
        if (activity != kCFRunLoopBeforeSources && activity != kCFRunLoopAfterWaiting &&
            activity != kCFRunLoopBeforeTimers) {
            // Waiting for input is not a stall. No polling while idle.
            _deadline = 0;
            dispatch_source_set_timer(_timer, DISPATCH_TIME_FOREVER, DISPATCH_TIME_FOREVER, 0);
            return;
        }

        // One deadline per phase. A new phase resets the entire consecutive window.
        uint64_t ms = (uint64_t)_limitMillisecond * _standstillCount;
        uint64_t delay = MIN(ms, INT64_MAX / NSEC_PER_MSEC) * NSEC_PER_MSEC;
        _deadline = clock_gettime_nsec_np(CLOCK_UPTIME_RAW) + delay;
        dispatch_source_set_timer(_timer, dispatch_time(DISPATCH_TIME_NOW, delay), DISPATCH_TIME_FOREVER, 0);
    }
}

- (void)timerFired:(dispatch_source_t)timer sampler:(YZCallStack *)sampler {
    @synchronized (self) {
        // Previously enqueued events may arrive after a restart or a new deadline.
        if (timer != _timer || !_deadline) return;
        uint64_t now = clock_gettime_nsec_np(CLOCK_UPTIME_RAW);
        if (now < _deadline) {
            dispatch_source_set_timer(timer, dispatch_time(DISPATCH_TIME_NOW, _deadline - now),
                                      DISPATCH_TIME_FOREVER, 0);
            return;
        }
        _deadline = 0;
    }

    // Never block run loop progress on unwinding, disk I/O or client code.
    NSString *stack = [sampler sample];
    @synchronized (self) {
        if (timer != _timer) return;
    }
    self.lastStack = stack;
    [self recordStack:stack];
    void (^callback)(void);
    @synchronized (self) {
        if (timer != _timer) return;
        callback = self.callbackWhenStandStill;
    }
    if (callback) callback();
}

- (void)recordStack:(NSString *)stack {
    [[YZLogFile sharedInstance] writefile:stack];
}

- (void)endMonitor {
    NSAssert(NSThread.isMainThread, @"Stop on the main thread");
    [self invalidate];
}

- (void)invalidate {
    @synchronized (self) {
        if (_timer) dispatch_source_cancel(_timer);
        _timer = nil;
        _deadline = 0;
    }
    if (_observer) {
        CFRunLoopObserverInvalidate(_observer);
        CFRelease(_observer);
        _observer = NULL;
    }
}

- (void)dealloc {
    [self invalidate];
}
@end
