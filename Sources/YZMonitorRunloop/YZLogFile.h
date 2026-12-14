//
//  YZLogFile.h
//  YZMonitorRunLoopDemo
//
//  Created by eagleon 2019/6/18.
//  Copyright © 2019 yongzhen. Licensed under the MIT License.
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface YZLogFile : NSObject
/// 日志大小超过该值时，下次写入前归档到本地。单位 KB，默认 50。
@property (nonatomic,assign) float MAXFileLength;

- (void)writefile:(NSString *)string;
+ (instancetype)sharedInstance;
@end

NS_ASSUME_NONNULL_END
