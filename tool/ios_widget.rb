# Adds the «GharsWidget» WidgetKit extension (ios/GharsWidget) to ios/Runner.xcodeproj and embeds it in
# the app. Run on the Mac after `flutter build ios --config-only` (which runs pod install), with the app's
# version and build number so the extension's match. Does nothing when the target is already there.
#   ruby tool/ios_widget.rb 1.53.0 65.12
require 'xcodeproj'

version, build = ARGV
proj = Xcodeproj::Project.open(File.join(__dir__, '..', 'ios', 'Runner.xcodeproj'))
app = proj.targets.find { |t| t.name == 'Runner' }
widget = proj.targets.find { |t| t.name == 'GharsWidget' }

unless widget
  widget = proj.new_target(:app_extension, 'GharsWidget', :ios, '16.0', nil, :swift)
  group = proj.main_group.find_subpath('GharsWidget', true)
  group.set_source_tree('<group>')
  group.set_path('GharsWidget')
  widget.add_file_references([group.new_reference('GharsWidget.swift')])
  group.new_reference('Info.plist')
  group.new_reference('GharsWidget.entitlements')
  widget.add_system_frameworks(%w[WidgetKit SwiftUI])

  # Embed the extension in the app (PlugIns) and build it first.
  embed = app.new_copy_files_build_phase('Embed Foundation Extensions')
  embed.symbol_dst_subfolder_spec = :plug_ins
  embed.add_file_reference(widget.product_reference, true).settings = { 'ATTRIBUTES' => ['RemoveHeadersOnCopy'] }
  app.add_dependency(widget)

  # new_copy_files_build_phase puts the phase last, after Flutter's 'Thin Binary' script, and Xcode then
  # stops with "Cycle inside Runner". Embedding the extension before 'Thin Binary' breaks the cycle.
  app.build_phases.delete(embed)
  at = app.build_phases.index { |p| p.respond_to?(:name) && p.name == 'Thin Binary' } || app.build_phases.length
  app.build_phases.insert(at, embed)

  runner_group = proj.main_group.find_subpath('Runner', false)
  runner_group&.new_reference('Runner.entitlements') unless runner_group&.files&.any? { |f| f.path == 'Runner.entitlements' }
end

team = ENV['APPLE_TEAM_ID']
widget.build_configurations.each do |c|
  s = c.build_settings
  s['PRODUCT_NAME'] = 'GharsWidget'
  s['PRODUCT_BUNDLE_IDENTIFIER'] = 'com.sadaqa.ghars.GharsWidget'
  s['INFOPLIST_FILE'] = 'GharsWidget/Info.plist'
  s['GENERATE_INFOPLIST_FILE'] = 'NO'
  s['CODE_SIGN_ENTITLEMENTS'] = 'GharsWidget/GharsWidget.entitlements'
  s['CODE_SIGN_STYLE'] = 'Automatic'
  s['DEVELOPMENT_TEAM'] = team if team && !team.empty?
  s['IPHONEOS_DEPLOYMENT_TARGET'] = '16.0'
  s['TARGETED_DEVICE_FAMILY'] = '1,2'
  s['SWIFT_VERSION'] = '5.0'
  s['SKIP_INSTALL'] = 'YES'
  s['APPLICATION_EXTENSION_API_ONLY'] = 'YES'
  s['LD_RUNPATH_SEARCH_PATHS'] = ['$(inherited)', '@executable_path/Frameworks', '@executable_path/../../Frameworks']
  s['MARKETING_VERSION'] = version if version
  s['CURRENT_PROJECT_VERSION'] = build if build
  s['ENABLE_BITCODE'] = 'NO'
end
app.build_configurations.each { |c| c.build_settings['CODE_SIGN_ENTITLEMENTS'] = 'Runner/Runner.entitlements' }
proj.save
puts "GharsWidget: #{widget.uuid} (#{version} / #{build})"
