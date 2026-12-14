//
//  YZLogFile.m
//  YZMonitorRunLoopDemo
//
//  Created by eagle on 2019/6/18.
//  Copyright © 2019 yongzhen. Licensed under the MIT License.
//

#import "YZLogFile.h"
#if SWIFT_PACKAGE
#import <ZipArchive.h>
#else
#import <SSZipArchive/SSZipArchive.h>
#endif
#import <sys/utsname.h>
#import <stdio.h>

static const float DefaultMAXLogFileLength = 50;
@implementation YZLogFile
#pragma mark -  日志模块
+ (instancetype)sharedInstance {
    static dispatch_once_t onceToken;
    static YZLogFile *cls;
    dispatch_once(&onceToken, ^{
        cls = [[[self class] alloc] init];
    });
    return cls;
}

- (NSString *)getLogPath {
    NSString *cache = NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES).firstObject;
    return [cache stringByAppendingPathComponent:@"Caton.log"];
}

- (NSString *)getLogZipPath {
    return [[[self getLogPath] stringByDeletingPathExtension] stringByAppendingPathExtension:@"zip"];
}

- (BOOL)archiveLogAtPath:(NSString *)filePath {
    // 同目录临时文件写入成功后再替换，失败时保留已有压缩包和原日志。
    NSString *zipPath = [self getLogZipPath];
    NSString *temporaryPath = [zipPath stringByAppendingPathExtension:NSUUID.UUID.UUIDString];
    if ([SSZipArchive createZipFileAtPath:temporaryPath withFilesAtPaths:@[filePath] withPassword:nil] &&
        rename(temporaryPath.fileSystemRepresentation, zipPath.fileSystemRepresentation) == 0) {
        return YES;
    }
    [[NSFileManager defaultManager] removeItemAtPath:temporaryPath error:NULL];
    NSLog(@"卡顿日志归档失败，继续追加到原日志");
    return NO;
}

- (void)writefile:(NSString *)string {
    @synchronized (self) {
        NSString *filePath = [self getLogPath];
        NSFileManager *files = NSFileManager.defaultManager;
        BOOL newLog = ![files fileExistsAtPath:filePath];
        if (!newLog) {
            unsigned long long size = [files attributesOfItemAtPath:filePath error:NULL].fileSize;
            float limit = self.MAXFileLength > 0 ? self.MAXFileLength : DefaultMAXLogFileLength;
            if (size > limit * 1024) {
                newLog = [self archiveLogAtPath:filePath];
            }
        }

        NSDateFormatter *formatter = [[NSDateFormatter alloc] init];
        formatter.dateFormat = @"yyyy-MM-dd HH:mm:ss";
        NSString *entry = [NSString stringWithFormat:@"\n%@\n%@", [formatter stringFromDate:NSDate.date], string];
        if (newLog) {
            // 首次写入和归档后都将文件头、当前堆栈一起写入。
            struct utsname device = {0};
            uname(&device);
            NSString *log = [NSString stringWithFormat:@"卡顿日志\nOS %@\nDevice %s%@",
                             NSProcessInfo.processInfo.operatingSystemVersionString, device.machine, entry];
            NSError *error = nil;
            if (![log writeToFile:filePath atomically:YES encoding:NSUTF8StringEncoding error:&error]) {
                NSLog(@"创建卡顿日志失败: %@", error);
            }
            return;
        }

        // 磁盘写满时记录错误，避免 NSFileHandle 写入异常让被监控的应用崩溃。
        FILE *file = fopen(filePath.fileSystemRepresentation, "ab");
        if (!file) {
            NSLog(@"无法打开卡顿日志");
            return;
        }
        NSData *data = [entry dataUsingEncoding:NSUTF8StringEncoding];
        size_t written = fwrite(data.bytes, 1, data.length, file);
        if (fclose(file) != 0 || written != data.length) {
            NSLog(@"追加卡顿日志失败");
        }
    }
}

@end
