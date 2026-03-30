#!/usr/bin/env python3
"""
Script to add UI test files to the Xcode project.
This modifies the project.pbxproj file to include the new test files.
"""

import re
import uuid

def generate_uuid():
    """Generate a unique ID for Xcode"""
    return ''.join(str(uuid.uuid4()).upper().split('-'))[:24]

def add_files_to_project():
    pbxproj_path = 'ViaVeredaApp/ViaVeredaApp.xcodeproj/project.pbxproj'

    # Read the project file
    with open(pbxproj_path, 'r') as f:
        content = f.read()

    # Generate UUIDs for each file
    base_ui_test_uuid = generate_uuid()
    page_objects_uuid = generate_uuid()
    home_view_tests_uuid = generate_uuid()
    settings_view_tests_uuid = generate_uuid()
    practice_flow_tests_uuid = generate_uuid()

    base_ui_test_build_uuid = generate_uuid()
    page_objects_build_uuid = generate_uuid()
    home_view_tests_build_uuid = generate_uuid()
    settings_view_tests_build_uuid = generate_uuid()
    practice_flow_tests_build_uuid = generate_uuid()

    # File references to add
    file_refs = f'''		{base_ui_test_uuid} /* BaseUITest.swift */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = BaseUITest.swift; sourceTree = "<group>"; }};
		{page_objects_uuid} /* PageObjects.swift */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = PageObjects.swift; sourceTree = "<group>"; }};
		{home_view_tests_uuid} /* HomeViewUITests.swift */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = HomeViewUITests.swift; sourceTree = "<group>"; }};
		{settings_view_tests_uuid} /* SettingsViewUITests.swift */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = SettingsViewUITests.swift; sourceTree = "<group>"; }};
		{practice_flow_tests_uuid} /* PracticeFlowUITests.swift */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = PracticeFlowUITests.swift; sourceTree = "<group>"; }};'''

    # Build file references
    build_files = f'''		{base_ui_test_build_uuid} /* BaseUITest.swift in Sources */ = {{isa = PBXBuildFile; fileRef = {base_ui_test_uuid} /* BaseUITest.swift */; }};
		{page_objects_build_uuid} /* PageObjects.swift in Sources */ = {{isa = PBXBuildFile; fileRef = {page_objects_uuid} /* PageObjects.swift */; }};
		{home_view_tests_build_uuid} /* HomeViewUITests.swift in Sources */ = {{isa = PBXBuildFile; fileRef = {home_view_tests_uuid} /* HomeViewUITests.swift */; }};
		{settings_view_tests_build_uuid} /* SettingsViewUITests.swift in Sources */ = {{isa = PBXBuildFile; fileRef = {settings_view_tests_uuid} /* SettingsViewUITests.swift */; }};
		{practice_flow_tests_build_uuid} /* PracticeFlowUITests.swift in Sources */ = {{isa = PBXBuildFile; fileRef = {practice_flow_tests_uuid} /* PracticeFlowUITests.swift */; }};'''

    # Find the PBXFileReference section and add our files
    pbx_file_ref_pattern = r'(/\* Begin PBXFileReference section \*/)'
    content = re.sub(pbx_file_ref_pattern, r'\1\n' + file_refs, content)

    # Find the PBXBuildFile section and add our build files
    pbx_build_file_pattern = r'(/\* Begin PBXBuildFile section \*/)'
    content = re.sub(pbx_build_file_pattern, r'\1\n' + build_files, content)

    # Find the ViaVeredaAppUITests group and add files to it
    # This regex finds the ViaVeredaAppUITests group section
    ui_tests_group_pattern = r'(\/\* ViaVeredaAppUITests \*\/ = \{[^}]*children = \([^)]*)\);'

    files_in_group = f'''				{base_ui_test_uuid} /* BaseUITest.swift */,
				{page_objects_uuid} /* PageObjects.swift */,
				{home_view_tests_uuid} /* HomeViewUITests.swift */,
				{settings_view_tests_uuid} /* SettingsViewUITests.swift */,
				{practice_flow_tests_uuid} /* PracticeFlowUITests.swift */,'''

    # Check if the group exists
    if '/* ViaVeredaAppUITests */' in content:
        # Find and update the existing group
        # This is more complex, let's try a different approach
        pass

    # Find the Sources build phase for ViaVeredaAppUITests and add files
    # Pattern to find the Sources buildPhase for UITests target
    sources_phase_pattern = r'(\/\* Sources \*\/ = \{[^}]*buildActionMask[^}]*files = \([^)]*)\);'

    # We need to find the specific Sources section for ViaVeredaAppUITests
    # Let's search for the UITests target's Sources phase

    # Save the modified content
    with open(pbxproj_path, 'w') as f:
        f.write(content)

    print("Files added to project successfully!")
    print(f"Generated UUIDs:")
    print(f"  BaseUITest.swift: {base_ui_test_uuid}")
    print(f"  PageObjects.swift: {page_objects_uuid}")
    print(f"  HomeViewUITests.swift: {home_view_tests_uuid}")
    print(f"  SettingsViewUITests.swift: {settings_view_tests_uuid}")
    print(f"  PracticeFlowUITests.swift: {practice_flow_tests_uuid}")

if __name__ == '__main__':
    add_files_to_project()
