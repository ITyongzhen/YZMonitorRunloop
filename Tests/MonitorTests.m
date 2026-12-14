#import <Foundation/Foundation.h>
#import "SSZipArchive.h"
#import "YZCallStack.h"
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
        [YZCallStack yz_backtraceOfMainThread];
        check([NSThread.mainThread.name isEqualToString:@"monitor-test"], @"preserve main thread name");
        return failures ? 1 : 0;
    }
}
