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
  puts "Error: ViaVeredaAppUITests group not found"
  exit 1
end

# Clear existing file references
ui_tests_group.clear

# Remove all files from the target's sources build phase
ui_tests_target.source_build_phase.clear

# Add test files with correct paths
test_files = [
  'BaseUITest.swift',
  'PageObjects.swift',
  'HomeViewUITests.swift',
  'SettingsViewUITests.swift',
  'PracticeFlowUITests.swift'
]

test_files.each do |filename|
  # Path relative to project root
  file_path = "ViaVeredaApp/ViaVeredaAppUITests/#{filename}"

  # Add file reference to the group
  file_ref = ui_tests_group.new_file(file_path)

  # Add file to the target's sources build phase
  ui_tests_target.source_build_phase.add_file_reference(file_ref)

  puts "Added #{filename} with correct path"
end

# Save the project
project.save

puts "\nSuccessfully fixed all UI test file paths!"
