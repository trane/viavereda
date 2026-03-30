#!/usr/bin/env ruby

require 'xcodeproj'

project_path = 'ViaVeredaApp/ViaVeredaApp.xcodeproj'
project = Xcodeproj::Project.open(project_path)

# Find the UITests target
ui_tests_target = project.targets.find { |t| t.name == 'ViaVeredaAppUITests' }

if ui_tests_target.nil?
  puts "Error: ViaVeredaAppUITests target not found"
  exit 1
end

# Find the UITests group
ui_tests_group = project.main_group.groups.find { |g| g.name == 'ViaVeredaAppUITests' }

if ui_tests_group.nil?
  # Create the group
  ui_tests_group = project.main_group.new_group('ViaVeredaAppUITests')
end

# Clear existing file references
ui_tests_group.clear

# Remove all files from the target's sources build phase
ui_tests_target.source_build_phase.clear

# Set the group's path relative to the project
ui_tests_group.path = 'ViaVeredaAppUITests'
ui_tests_group.source_tree = '<group>'

# Add test files with simple names (they'll be relative to the group path)
test_files = [
  'BaseUITest.swift',
  'PageObjects.swift',
  'HomeViewUITests.swift',
  'SettingsViewUITests.swift',
  'PracticeFlowUITests.swift'
]

test_files.each do |filename|
  # Add file reference to the group with simple name (relative to group)
  file_ref = ui_tests_group.new_file(filename)
  file_ref.source_tree = '<group>'

  # Add file to the target's sources build phase
  ui_tests_target.source_build_phase.add_file_reference(file_ref)

  puts "Added #{filename}"
end

# Save the project
project.save

puts "\nSuccessfully fixed all UI test file paths!"
puts "Group path: #{ui_tests_group.path}"
