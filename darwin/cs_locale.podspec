Pod::Spec.new do |s|
  s.name             = 'cs_locale'
  s.version          = '0.1.0'
  s.summary          = "Tells Flutter when the device's locale settings change."
  s.description      = <<-DESC
The iOS and macOS side of the cs_locale Flutter plugin. It announces changes to
the system's languages, region and number format.
                       DESC
  s.homepage         = 'https://cypherstack.com'
  s.license          = { :type => 'MIT', :file => '../LICENSE' }
  s.author           = 'Cypher Stack LLC'
  s.source           = { :path => '.' }
  s.source_files     = 'cs_locale/Sources/cs_locale/**/*.swift'
  s.ios.dependency 'Flutter'
  s.osx.dependency 'FlutterMacOS'
  s.ios.deployment_target = '15.0'
  s.osx.deployment_target = '12.0'
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES' }
  s.swift_version = '5.0'
end
