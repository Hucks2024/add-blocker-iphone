# Rebuilds AdBlocker.xcodeproj. Only needed after adding or removing files.
#   gem install xcodeproj && ruby scripts/generate_project.rb
require 'xcodeproj'
require 'fileutils'

root = File.expand_path('..', __dir__)
path = File.join(root, 'AdBlocker.xcodeproj')
FileUtils.rm_rf(path)
project = Xcodeproj::Project.new(path)

groups = %w[Config Shared App ContentBlocker].to_h { |n| [n, project.main_group.new_group(n, n)] }
config = groups['Config'].new_file('Settings.xcconfig')
project.build_configurations.each { |c| c.base_configuration_reference = config }

app = project.new_target(:application, 'AdBlocker', :ios, '16.0', nil, :swift)
ext = project.new_target(:app_extension, 'ContentBlocker', :ios, '16.0', nil, :swift)

# Swift links system frameworks itself; the default reference hard-codes an SDK version.
[app, ext].each { |t| t.frameworks_build_phase.clear }
project.frameworks_group.remove_from_project

add = lambda do |dir, targets|
  Dir.children(File.join(root, dir)).sort.each do |name|
    ref = groups[dir].new_file(name)
    targets.each do |t|
      t.source_build_phase.add_file_reference(ref) if name.end_with?('.swift')
      t.resources_build_phase.add_file_reference(ref) if name.end_with?('.json')
    end
  end
end
add.call('Shared', [app, ext])
add.call('App', [app])
add.call('ContentBlocker', [ext])

common = {
  'CODE_SIGN_STYLE' => 'Automatic',
  'CURRENT_PROJECT_VERSION' => '1',
  'MARKETING_VERSION' => '1.0',
  'GENERATE_INFOPLIST_FILE' => 'YES',
  'INFOPLIST_KEY_CFBundleDisplayName' => 'Ad Blocker',
  'PRODUCT_NAME' => '$(TARGET_NAME)',
  'SWIFT_VERSION' => '5.0',
  'TARGETED_DEVICE_FAMILY' => '1,2'
}
app.build_configurations.each do |c|
  c.build_settings.delete('ASSETCATALOG_COMPILER_APPICON_NAME')
  c.build_settings.delete('ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME')
  c.build_settings.merge!(common,
    'PRODUCT_BUNDLE_IDENTIFIER' => '$(APP_BUNDLE_ID)',
    'INFOPLIST_FILE' => 'App/Info.plist',
    'CODE_SIGN_ENTITLEMENTS' => 'App/App.entitlements',
    'LD_RUNPATH_SEARCH_PATHS' => ['$(inherited)', '@executable_path/Frameworks'],
    'INFOPLIST_KEY_UILaunchScreen_Generation' => 'YES',
    'INFOPLIST_KEY_UIApplicationSceneManifest_Generation' => 'YES',
    'INFOPLIST_KEY_UISupportedInterfaceOrientations_iPhone' => 'UIInterfaceOrientationPortrait',
    'INFOPLIST_KEY_UISupportedInterfaceOrientations_iPad' =>
      'UIInterfaceOrientationPortrait UIInterfaceOrientationPortraitUpsideDown UIInterfaceOrientationLandscapeLeft UIInterfaceOrientationLandscapeRight')
end
ext.build_configurations.each do |c|
  c.build_settings.merge!(common,
    'PRODUCT_BUNDLE_IDENTIFIER' => '$(APP_BUNDLE_ID).ContentBlocker',
    'INFOPLIST_FILE' => 'ContentBlocker/Info.plist',
    'CODE_SIGN_ENTITLEMENTS' => 'ContentBlocker/ContentBlocker.entitlements',
    'APPLICATION_EXTENSION_API_ONLY' => 'YES',
    'SKIP_INSTALL' => 'YES',
    'LD_RUNPATH_SEARCH_PATHS' => ['$(inherited)', '@executable_path/Frameworks', '@executable_path/../../Frameworks'])
end

app.add_dependency(ext)
embed = app.new_copy_files_build_phase('Embed App Extensions')
embed.symbol_dst_subfolder_spec = :plug_ins
embed.add_file_reference(ext.product_reference).settings = { 'ATTRIBUTES' => ['RemoveHeadersOnCopy'] }

project.save
scheme = Xcodeproj::XCScheme.new
scheme.configure_with_targets(app, nil)
scheme.save_as(path, 'AdBlocker')
