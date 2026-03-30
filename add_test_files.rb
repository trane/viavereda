#!/usr/bin/env ruby

# First, install xcodeproj gem if not already installed:
# gem install xcodeproj

require 'xcodeproj'

project_path = 'ViaVeredaApp/ViaVeredaApp.xcodeproj'
project = Xcodeproj::Project.open(project_path)

# Find the UITests target
ui_tests_target = project.targets.find { |t| t.name == 'ViaVeredaAppUITests' }

if ui_tests_target.nil?
  puts "Error: ViaVeredaAppUITests target not found"
  exit 1
end

# Find or create the UITests group
ui_tests_group = project.main_group.groups.find { |g| g.name == 'ViaVeredaAppUITests' } ||
                 project.main_group.new_group('ViaVeredaAppUITests', 'ViaVeredaAppUITests')

# Add test files
test_files = [
  'BaseUITest.swift',
  'PageObjects.swift',
  'HomeViewUITests.swift',
  'SettingsViewUITests.swift',
  'PracticeFlowUITests.swift'
]

test_files.each do |filename|
  file_path = "ViaVeredaAppUITests/#{filename}"

  # Add file reference to the group
  file_ref = ui_tests_group.new_file(file_path)

  # Add file to the target's sources build phase
  ui_tests_target.source_build_phase.add_file_reference(file_ref)

  puts "Added #{filename} to project"
end

# Save the project
project.save

puts "\nSuccessfully added all UI test files to the Xcode project!"
puts "You can now run the UI tests."
