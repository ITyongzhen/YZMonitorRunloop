import YZMonitorRunloop

let monitor = YZMonitorRunloop.shared()
precondition(monitor.limitMillisecond == 50 && monitor.standstillCount == 1)
monitor.callbackWhenStandStill = { print("stall") }
monitor.startMonitor()
monitor.endMonitor()
print("PASS SwiftPM client")
