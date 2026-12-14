# YZMonitorRunloop

[简体中文](README.md) · [Changelog](CHANGELOG.md) · [MIT](LICENSE)

An Objective-C library for detecting iOS main run loop stalls from Swift or Objective-C. A stalled phase produces a single local stack sample. Progress re-arms the monitor. The library does not upload logs.

<img align="right" src="Docs/demo.png" width="240" alt="Demo displaying a single main thread sample after a one-second stall">

## Try the demo

Use Xcode, CocoaPods and an iOS 15.5+ simulator. From the repository root, run these commands, then run the app in Xcode.

```sh
cd YZMonitorRunLoopDemo
pod install
open YZMonitorRunLoopDemo.xcworkspace
```

The first button runs a 30 ms task, below the demo threshold of 250 ms. The second intentionally blocks the UI for one second. After recovery the counter should increase by one and show a stack containing `sleepForTimeInterval:`. Turn the switch off to repeat without recording. The optional launch argument `--simulate-stall` triggers one stall automatically.

<br clear="right">

## Install

Choose one method. Both require iOS 15.5+ and resolve ZipArchive.

**Swift Package Manager** (Swift tools 5.9+)

Add this URL in Xcode, choose version `0.1.0` and link the `YZMonitorRunloop` product to your app target.

```swift
.package(url: "https://github.com/ITyongzhen/YZMonitorRunloop.git", exact: "0.1.0")
```

**CocoaPods** (Git tag)

```ruby
platform :ios, '15.5'
target 'YourApp' do
  pod 'YZMonitorRunloop', :git => 'https://github.com/ITyongzhen/YZMonitorRunloop.git', :tag => '0.1.0'
end
```

## Usage

Configure, start and stop on the main thread. The callback runs on a background serial queue. Dispatch UI work back to the main queue and avoid strong reference cycles.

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

Call `endMonitor()` when the app resigns active and `startMonitor()` when it becomes active. Both calls are idempotent. Stopping cancels pending samples. A callback already running can finish.

| Property | Default | Behavior |
| --- | --- | --- |
| `limitMillisecond` | 50 | Duration of one interval, minimum 20 ms |
| `standstillCount` | 1 | Consecutive intervals required in the same phase, minimum 1 |
| `lastStack` | nil | Most recent stack on this instance, empty until the first sample |

## Interpreting a sample

The monitor observes the main run loop in common modes. It arms a one-shot timer before processing timers or sources and after waking. The threshold is `limitMillisecond × standstillCount`. A new phase resets the deadline and picks up configuration changes. Idle waits do not count.

A Release run on the iOS 18.6 simulator produced this excerpt.

```text
Main thread
00  libsystem_kernel.dylib  __semwait_signal + 8
01  Foundation  +[NSThread sleepForTimeInterval:] + 152
```

- Samples go to `Library/Caches/Caton.log` inside the app sandbox. Once the log exceeds 50 KB, the next write archives it to `Caton.zip`. Only the latest archive is retained. If archiving fails, logging continues in the original file. iOS may purge caches.
- Sampling does not suspend the main thread. Optimizations, stripped symbols, missing frame pointers or recovery during sampling may produce partial stacks. This detector cannot identify every dropped frame, launch delay or background stall.
- Logs contain device and OS details, timestamps and possible function names. Review retention for your app and redact logs before sharing.

## Tests

Boot one iOS 15.5+ simulator or pass its UDID as the first argument to each script.

```sh
bash Tests/run.sh
bash Tests/swiftpm.sh
pod lib lint YZMonitorRunloop.podspec --platforms=ios --use-libraries
```

Use `bash Tests/run.sh <UDID> --demo` to also install and launch an isolated demo, check its simulated stall and uninstall it.

The first script builds the demo in a temporary directory and exercises the run loop, lifecycle, callback and log rotation. The second builds and runs a separate Swift client. For bug reports include the OS, device or simulator, thresholds, reproduction steps and a redacted sample.

See [LICENSE](LICENSE) and [third-party notices](NOTICE.md).
