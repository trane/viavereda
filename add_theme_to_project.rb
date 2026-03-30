#!/usr/bin/env ruby
require 'xcodeproj'

project_path = 'ViaVeredaApp/ViaVeredaApp.xcodeproj'
project = Xcodeproj::Project.open(project_path)

# Find the target
target = project.targets.find { |t| t.name == 'ViaVeredaApp' }

# Find the Design group
design_group = project.main_group.find_subpath('../Via Vereda/Design', false)

if design_group.nil?
  puts "Design group not found"
  exit 1
end

# Add Theme.swift file reference
theme_file_ref = design_group.new_reference('../Via Vereda/Design/Theme.swift')

# Add to build phase
target.source_build_phase.add_file_reference(theme_file_ref)

# Save the project
project.save

puts "Theme.swift added to project successfully"
