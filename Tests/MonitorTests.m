#import <Foundation/Foundation.h>
#import <SSZipArchive/SSZipArchive.h>
#import "YZMonitorRunloop.h"
#import "YZLogFile.h"

// 测试只读写独立的临时目录，不触碰 Demo 的日志。
@interface TestLog : YZLogFile
@property (nonatomic, copy) NSString *directory;
@property (nonatomic, copy) NSString *archivePath;
@end

@implementation TestLog
- (NSString *)getLogPath { return [self.directory stringByAppendingPathComponent:@"Caton.log"]; }
- (NSString *)getLogZipPath { return self.archivePath; }
@end

static NSString *readLog(NSString *path) {
    return [NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:NULL];
}

static int failures;
static void check(BOOL passed, NSString *name) {
    NSLog(@"%@ %@", passed ? @"PASS" : @"FAIL", name);
    if (!passed) failures++;
}

// Exercise the real run loop and sampler without writing to the app cache.
@interface TestMonitor : YZMonitorRunloop
@property (atomic, copy) NSString *sample;
@property (atomic) NSUInteger samples;
@property (atomic) NSUInteger callbacks;
@property (atomic) BOOL callbackOnMain;
@end

@implementation TestMonitor
- (void)recordStack:(NSString *)stack {
    self.sample = stack;
    self.samples += 1;
}
@end

static void runFor(NSTimeInterval seconds) {
    [NSRunLoop.mainRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:seconds]];
}

static void blockMainFor(NSTimeInterval seconds) {
    [NSTimer scheduledTimerWithTimeInterval:0.03 repeats:NO block:^(NSTimer *timer) {
        [NSThread sleepForTimeInterval:seconds];
    }];
    runFor(seconds + 0.25);
}

static void testRunLoop(void) {
    TestMonitor *monitor = [TestMonitor new];
    check(monitor.lastStack == nil, @"no stack before first sample");
    check(monitor.limitMillisecond == 50 && monitor.standstillCount == 1, @"defaults");
    monitor.limitMillisecond = -1;
    monitor.standstillCount = 0;
    check(monitor.limitMillisecond == 20 && monitor.standstillCount == 1, @"clamp invalid thresholds");
    monitor.limitMillisecond = 60;
    monitor.standstillCount = 3;
    __weak TestMonitor *weakMonitor = monitor;
    monitor.callbackWhenStandStill = ^{
        weakMonitor.callbackOnMain = NSThread.isMainThread;
        weakMonitor.callbacks += 1;
    };

    [monitor startMonitor];
    [monitor startMonitor];
    runFor(0.35);
    check(monitor.samples == 0, @"idle run loop");
    blockMainFor(0.09);
    blockMainFor(0.09);
    check(monitor.samples == 0, @"separated short tasks do not accumulate");
    blockMainFor(0.8);
    check(monitor.samples == 1 && monitor.callbacks == 1, @"one stall after repeated starts");
    check([monitor.sample containsString:@"00  "] && !monitor.callbackOnMain, @"stack and background callback");
    check([monitor.lastStack isEqualToString:monitor.sample], @"public stack matches recorded sample");
    blockMainFor(0.45);
    check(monitor.samples == 2 && monitor.callbacks == 2, @"next stall after recovery");

    [monitor endMonitor];
    [monitor endMonitor];
    blockMainFor(0.35);
    check(monitor.callbacks == 2 && monitor.samples == 2, @"no sampling after stop");
    for (int i = 0; i < 10; i++) {
        [monitor startMonitor];
        [monitor endMonitor];
    }
    [monitor startMonitor];
    blockMainFor(0.45);
    check(monitor.callbacks == 3 && monitor.samples == 3, @"restart has one active observer");
    [monitor endMonitor];
}

int main(void) {
    @autoreleasepool {
        NSFileManager *files = NSFileManager.defaultManager;
        TestLog *log = [TestLog new];
        log.directory = [NSTemporaryDirectory() stringByAppendingPathComponent:NSUUID.UUID.UUIDString];
        if (![files createDirectoryAtPath:log.directory withIntermediateDirectories:YES attributes:nil error:NULL]) {
            return 2;
        }
        log.archivePath = [log.directory stringByAppendingPathComponent:@"Caton.zip"];
        NSString *path = [log getLogPath];
        [log writefile:@"first"];
        check([readLog(path) hasSuffix:@"\nfirst"], @"first stack");
        [log writefile:@"second"];
        NSString *beforeRotation = readLog(path);
        check([beforeRotation containsString:@"\nfirst\n"] && [beforeRotation hasSuffix:@"\nsecond"], @"append");

        log.MAXFileLength = 0.001;
        [log writefile:@"third"];
        NSString *extracted = [log.directory stringByAppendingPathComponent:@"extracted"];
        check([SSZipArchive unzipFileAtPath:log.archivePath toDestination:extracted] &&
              [readLog([extracted stringByAppendingPathComponent:@"Caton.log"]) isEqualToString:beforeRotation],
              @"archive contains previous log");
        NSString *rotated = readLog(path);
        check([rotated hasPrefix:@"卡顿日志"] && [rotated hasSuffix:@"\nthird"] &&
              ![rotated containsString:@"\nsecond"], @"first stack after rotation");

        // 目录不能被压缩包替换，普通文件也不能作为压缩包的父目录。
        log.archivePath = log.directory;
        [log writefile:@"fourth"];
        check([readLog(path) containsString:@"\nthird\n"] && [readLog(path) hasSuffix:@"\nfourth"],
              @"preserve both stacks on archive replacement failure");
        log.archivePath = [path stringByAppendingPathComponent:@"invalid.zip"];
        [log writefile:@"fifth"];
        check([readLog(path) containsString:@"\nfourth\n"] && [readLog(path) hasSuffix:@"\nfifth"],
              @"preserve both stacks on compression failure");
        [files removeItemAtPath:log.directory error:NULL];

        NSThread.mainThread.name = @"monitor-test";
        testRunLoop();
        check([NSThread.mainThread.name isEqualToString:@"monitor-test"], @"preserve main thread name");
        return failures ? 1 : 0;
    }
}
