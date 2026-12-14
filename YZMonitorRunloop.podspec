Pod::Spec.new do |s|
  s.name             = 'YZMonitorRunloop'
  s.version          = '0.1.0'
  s.summary          = 'Detect iOS main run loop stalls and record one local stack sample per stall.'
  s.homepage         = 'https://github.com/ITyongzhen/YZMonitorRunloop'
  s.license          = { :type => 'MIT', :file => 'LICENSE' }
  s.author           = { 'ITyongzhen' => '23075407+ITyongzhen@users.noreply.github.com' }
  s.source           = { :git => s.homepage + '.git', :tag => s.version.to_s }
  s.ios.deployment_target = '15.5'
  s.source_files     = 'Sources/YZMonitorRunloop/**/*.{h,m}'
  s.public_header_files = 'Sources/YZMonitorRunloop/include/*.h'
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES' }
  s.requires_arc     = true
  s.dependency 'SSZipArchive', '~> 2.6'
end
