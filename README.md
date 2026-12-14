# YZMonitorRunloop

[![iOS](https://github.com/ITyongzhen/YZMonitorRunloop/actions/workflows/ios.yml/badge.svg)](https://github.com/ITyongzhen/YZMonitorRunloop/actions/workflows/ios.yml)
[English](README.en.md) · [发布记录](CHANGELOG.md) · [MIT](LICENSE)

一个用 Objective-C 编写的 iOS 主线程卡顿监控库，支持 Swift。主线程在同一个 RunLoop 阶段阻塞超过阈值时，库会采集一次调用栈并写入本地。主线程恢复后，下一次卡顿可以再次触发。库本身不上传日志。

<img align="right" src="Docs/demo.png" alt="模拟器实测，阻塞一秒后显示一条主线程堆栈" width="250">

## 先跑 Demo

需要 iOS 15.5 或以上的模拟器、Xcode 和 CocoaPods。在仓库根目录执行以下命令，然后在 Xcode 里运行 Demo。

```sh
cd YZMonitorRunLoopDemo
pod install
open YZMonitorRunLoopDemo.xcworkspace
```

1. 点击「执行短任务」。30 ms 低于 Demo 的 250 ms 阈值，计数应保持不变。
2. 点击「模拟卡顿」。界面会刻意暂停 1 秒，恢复后计数应加 1，堆栈包含 `sleepForTimeInterval:`。
3. 关闭监控再重复操作，计数应保持不变。

Demo 只在前台活跃期间监听。只有传入启动参数 `--simulate-stall` 才会在启动后自动模拟一次卡顿。

<br clear="right">

## 安装

两种方式任选一种。库与 Demo 使用 ZipArchive 2.6 系列，最低系统为 iOS 15.5。

**Swift Package Manager**（Swift 工具链 5.9+）

在 Xcode 的 Add Package Dependencies 中使用仓库地址，选择版本 `0.1.0`，将产品 `YZMonitorRunloop` 添加到 App Target。

```swift
.package(url: "https://github.com/ITyongzhen/YZMonitorRunloop.git", exact: "0.1.0")
```

**CocoaPods**（从 Git 标签安装）

```ruby
platform :ios, '15.5'
target 'YourApp' do
  pod 'YZMonitorRunloop', :git => 'https://github.com/ITyongzhen/YZMonitorRunloop.git', :tag => '0.1.0'
end
```

## 开始监控

在主线程配置并启动。以下配置把单个阶段的阈值设为 250 ms。回调在后台串行队列执行，更新界面时请切回主线程。

```swift
import YZMonitorRunloop

let monitor = YZMonitorRunloop.shared()
monitor.limitMillisecond = 50
monitor.standstillCount = 5
monitor.callbackWhenStandStill = {
    print(YZMonitorRunloop.shared().lastStack ?? "")
}
monitor.startMonitor()
```

```objc
#import <YZMonitorRunloop/YZMonitorRunloop.h>

YZMonitorRunloop *monitor = [YZMonitorRunloop sharedInstance];
monitor.limitMillisecond = 50;
monitor.standstillCount = 5;
monitor.callbackWhenStandStill = ^{
    NSLog(@"%@", YZMonitorRunloop.sharedInstance.lastStack);
};
[monitor startMonitor];
```

建议在 App 失去活跃状态时调用 `endMonitor()`，恢复活跃后调用 `startMonitor()`。重复启停是安全的。停止会取消等待中的采样，已开始执行的回调可以正常结束。避免在回调中强引用持有该回调的对象。

| 参数 | 默认值 | 含义 |
| --- | --- | --- |
| `limitMillisecond` | 50 | 单个时间间隔，最小 20 ms |
| `standstillCount` | 1 | 连续间隔数，最小 1。不同阶段的短任务不会累加 |
| `lastStack` | nil | 当前实例最近一次采集的堆栈，首次采集前为空 |

## 如何解读记录

监控器在 common modes 中观察主线程 RunLoop。计时从处理定时器前、处理事件源前或唤醒后开始。每次进入新阶段都会重新计时，等待输入时暂停计时。单个阶段的阈值为 `limitMillisecond × standstillCount`，配置变更在下一阶段生效。

以下片段来自 iOS 18.6 模拟器上的 Release Demo，阻塞来自测试按钮使用的睡眠方法。

```text
Main thread
00  libsystem_kernel.dylib  __semwait_signal + 8
01  Foundation  +[NSThread sleepForTimeInterval:] + 152
```

- 记录写入 App 沙盒的 `Library/Caches/Caton.log`。当文件已超过 50 KB，下次写入前会将其压缩为 `Caton.zip`，保留最近一份归档。归档失败时继续追加原日志。系统可能清理缓存。
- 采样时不会暂停主线程。优化、符号裁剪、缺少帧指针或采样期间线程恢复都可能导致堆栈不完整。该工具无法覆盖所有掉帧、启动或后台问题。
- 日志包含设备型号标识、系统版本、时间和可能的函数名。接入方应自行评估存储策略，分享日志前请脱敏。

## 验证与贡献

先启动一台 iOS 15.5+ 模拟器。如果同时启动多台，请把目标 UDID 作为脚本的第一个参数。

```sh
bash Tests/run.sh
bash Tests/swiftpm.sh
pod lib lint YZMonitorRunloop.podspec --platforms=ios --use-libraries
```

使用 `bash Tests/run.sh <UDID> --demo` 可额外安装并启动临时 Demo，核验模拟卡顿的堆栈，随后自动卸载。

第一个脚本在临时目录中构建 Demo 并测试真实 RunLoop、去重、启停、回调和日志归档。第二个脚本构建并运行独立 Swift 客户端。提交问题时请附上系统版本、机型或模拟器、阈值、复现步骤和脱敏后的堆栈。

详见 [MIT 许可](LICENSE)及[依赖和历史来源](NOTICE.md)。
