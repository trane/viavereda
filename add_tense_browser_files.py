#!/usr/bin/env python3
"""
Script to add TenseBrowserView and TenseExplanationView files to the Xcode project.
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
    tense_browser_uuid = generate_uuid()
    tense_explanation_uuid = generate_uuid()

    tense_browser_build_uuid = generate_uuid()
    tense_explanation_build_uuid = generate_uuid()

    # File references to add
    file_refs = f'''		{tense_browser_uuid} /* TenseBrowserView.swift */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = TenseBrowserView.swift; sourceTree = "<group>"; }};
		{tense_explanation_uuid} /* TenseExplanationView.swift */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = TenseExplanationView.swift; sourceTree = "<group>"; }};'''

    # Build file references
    build_files = f'''		{tense_browser_build_uuid} /* TenseBrowserView.swift in Sources */ = {{isa = PBXBuildFile; fileRef = {tense_browser_uuid} /* TenseBrowserView.swift */; }};
		{tense_explanation_build_uuid} /* TenseExplanationView.swift in Sources */ = {{isa = PBXBuildFile; fileRef = {tense_explanation_uuid} /* TenseExplanationView.swift */; }};'''

    # Find the PBXFileReference section and add our files
    pbx_file_ref_pattern = r'(/\* Begin PBXFileReference section \*/)'
    content = re.sub(pbx_file_ref_pattern, r'\1\n' + file_refs, content, count=1)

    # Find the PBXBuildFile section and add our build files
    pbx_build_file_pattern = r'(/\* Begin PBXBuildFile section \*/)'
    content = re.sub(pbx_build_file_pattern, r'\1\n' + build_files, content, count=1)

    # Find the Settings group and add files to it
    # Pattern to match the Settings group's children array
    settings_group_pattern = r'(DDD269782EF6018400B00927 /\* Settings \*/ = \{\s+isa = PBXGroup;\s+children = \(\s+)(DDD269762EF6018400B00927 /\* SettingsView\.swift \*/,)'

    files_in_group = f'''{tense_browser_uuid} /* TenseBrowserView.swift */,
\t\t\t\t{tense_explanation_uuid} /* TenseExplanationView.swift */,
\t\t\t\t'''

    # Add files right before SettingsView.swift in the Settings group
    def replace_settings_group(match):
        return match.group(1) + files_in_group + match.group(2)

    content = re.sub(settings_group_pattern, replace_settings_group, content, count=1, flags=re.MULTILINE)

    # Find the Sources build phase for ViaVeredaApp target and add build files
    # We need to find where SettingsView.swift is in the Sources build phase and add nearby
    sources_pattern = r'(DDD2698C2EF6018400B00927 /\* SettingsView\.swift in Sources \*/,)'

    build_files_in_phase = f'''\t\t\t\t{tense_browser_build_uuid} /* TenseBrowserView.swift in Sources */,
\t\t\t\t{tense_explanation_build_uuid} /* TenseExplanationView.swift in Sources */,
\t\t\t\t'''

    # Add build files right before SettingsView.swift in Sources
    def replace_sources_phase(match):
        return build_files_in_phase + match.group(1)

    content = re.sub(sources_pattern, replace_sources_phase, content, count=1)

    # Save the modified content
    with open(pbxproj_path, 'w') as f:
        f.write(content)

    print("Files added to project successfully!")
    print(f"Generated UUIDs:")
    print(f"  TenseBrowserView.swift: {tense_browser_uuid}")
    print(f"  TenseExplanationView.swift: {tense_explanation_uuid}")

if __name__ == '__main__':
    add_files_to_project()
