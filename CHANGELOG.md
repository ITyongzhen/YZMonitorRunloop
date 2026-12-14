# Changelog

## 0.1.0 — 2026-12-14

First packaged release of YZMonitorRunloop for iOS.

- Install with Swift Package Manager or CocoaPods from the Git tag.
- Capture one main-thread stack per stalled phase, with safe repeated starts and stops, idle suppression and a background callback. Read the latest sample through `lastStack`.
- Preserve the first stack in new and rotated logs, and continue appending if archiving fails.
- Run the scene-based demo with 30 ms and 1 s tasks on iOS 15.5+. Exercise the library with simulator regression tests and a Swift client.

### Migration from the original demo

The library and demo now require iOS 15.5+ for ZipArchive 2.6. The demo previously targeted iOS 9. Replace copied source files with the package and import `YZMonitorRunloop`. Configure and start the monitor on the main thread. Only the monitor header is public. The previous device-permission helpers and arbitrary-thread stack APIs are no longer included.

[中文指南](README.md) · [English guide](README.en.md) · [MIT](LICENSE) · [Notices](NOTICE.md)
