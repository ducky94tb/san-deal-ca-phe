# Adds the DealWidget extension (app/ios/DealWidget) to Runner.xcodeproj:
# target, files, build settings, embedding in Runner. Safe to run again.
#   ruby scripts/add_ios_widget.rb
require 'xcodeproj'

ios = File.expand_path('../app/ios', __dir__)
project = Xcodeproj::Project.open(File.join(ios, 'Runner.xcodeproj'))
runner = project.targets.find { |t| t.name == 'Runner' }
abort 'No Runner target' unless runner

if project.targets.any? { |t| t.name == 'DealWidget' }
  puts 'DealWidget target already exists'
  exit
end

widget = project.new_target(:app_extension, 'DealWidget', :ios, '15.0')

group = project.main_group.new_group('DealWidget', 'DealWidget')
sources = %w[DealWidget.swift DealPicker.swift].map { |f| group.new_reference(f) }
group.new_reference('Info.plist')
group.new_reference('DealWidget.entitlements')
widget.add_file_references(sources)
widget.add_system_framework(%w[WidgetKit SwiftUI])

# Same configurations as Runner (Debug, Release, Profile), on the Flutter
# xcconfigs so FLUTTER_BUILD_NAME/NUMBER match the app's version.
flutter_xcconfig = {
  'Debug' => project.files.find { |f| f.path == 'Flutter/Debug.xcconfig' },
  'Release' => project.files.find { |f| f.path == 'Flutter/Release.xcconfig' },
  'Profile' => project.files.find { |f| f.path == 'Flutter/Release.xcconfig' },
}
runner.build_configurations.each do |rc|
  wc = widget.build_configurations.find { |c| c.name == rc.name } ||
       widget.add_build_configuration(rc.name, rc.name == 'Debug' ? :debug : :release)
  wc.base_configuration_reference = flutter_xcconfig[rc.name]
  s = wc.build_settings
  s['PRODUCT_BUNDLE_IDENTIFIER'] = 'vn.sandeal.sandeal.DealWidget'
  s['PRODUCT_NAME'] = '$(TARGET_NAME)'
  s['INFOPLIST_FILE'] = 'DealWidget/Info.plist'
  s['CODE_SIGN_ENTITLEMENTS'] = 'DealWidget/DealWidget.entitlements'
  s['CODE_SIGN_STYLE'] = 'Automatic'
  s['DEVELOPMENT_TEAM'] = rc.build_settings['DEVELOPMENT_TEAM'] if rc.build_settings['DEVELOPMENT_TEAM']
  s['IPHONEOS_DEPLOYMENT_TARGET'] = '15.0'
  s['SWIFT_VERSION'] = '5.0'
  s['TARGETED_DEVICE_FAMILY'] = '1'
  s['SKIP_INSTALL'] = 'YES'
  s['LD_RUNPATH_SEARCH_PATHS'] = ['$(inherited)', '@executable_path/Frameworks', '@executable_path/../../Frameworks']
  s['GENERATE_INFOPLIST_FILE'] = 'NO'
  s['ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME'] = 'AccentColor'
end

# Runner builds and embeds the extension. The embed phase goes before
# Flutter's "Thin Binary" script, or Xcode reports a dependency cycle.
runner.add_dependency(widget)
embed = runner.new_copy_files_build_phase('Embed Foundation Extensions')
embed.dst_subfolder_spec = Xcodeproj::Constants::COPY_FILES_BUILD_PHASE_DESTINATIONS[:plug_ins]
embed.add_file_reference(widget.product_reference).settings = { 'ATTRIBUTES' => ['RemoveHeadersOnCopy'] }
thin = runner.build_phases.find { |p| p.display_name == 'Thin Binary' }
runner.build_phases.delete(embed)
runner.build_phases.insert(runner.build_phases.index(thin) || runner.build_phases.size, embed)

project.save
puts 'Added DealWidget target'
