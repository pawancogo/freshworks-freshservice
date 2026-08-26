# frozen_string_literal: true

require 'yaml'
require 'json'
require 'open3'
Psych.safe_load(YAML.dump(:symbol), permitted_classes: [Symbol])

# Checks the migration files for changed features
#
# @param changed_features [Array<String>] The list of changed features
# @param yml_hash [Hash] The YAML hash containing feature information
# @param migration_needed [Boolean] Flag indicating if migration is needed
# @return [Array<String>] The list of migration file issues
def check_migration_files(changed_features, yml_hash, migration_needed)
  migration_files_issues = []
  return migration_files_issues unless changed_features.any?

  changed_features.each do |feature_name|
    next unless yml_hash['features'][feature_name]['migration']

    migration_file_path = "lib/erm/migrate/#{feature_name}.rb"
    migration_file_exists = File.exist?(migration_file_path)
    if migration_needed
      migration_files_issues << feature_name unless migration_file_exists
    else
      migration_files_issues << feature_name if migration_file_exists
    end
  end

  migration_files_issues
end

# This function is not used in the current version but is kept for future reference if needed
# Finds the nearest feature for a given line number
#
# @param features_line_map [Hash] The mapping of features to line numbers
# @param line_number [Integer] The line number
# @return [String] The nearest feature
def find_nearest_feature_for_line(features_line_map, line_number)
  nearest_line = features_line_map.keys.select { |k| k <= line_number }.max
  features_line_map[nearest_line]
end

# This function is not used in the current version but is kept for future reference if needed
# Extracts the changed lines from the diff output
#
# @param diff_output [String] The diff output
# @return [Array<Integer>] The list of changed line numbers
def extract_changed_lines(diff_output)
  diff_output.scan(/\@\@ -\d+(?:,\d+)? \+(\d+)(?:,(\d+))? \@\@/).map do |start, count|
    start = start.to_i
    count = count ? count.to_i : 1
    (start...(start + count)).to_a
  end.flatten
end

# Prints the added features based on the given action.
#
# @param features [Array] The array of added features.
# @param action [String] The action performed.
# @return [void]
def print_added_features(features, action)
  return unless features.any?

  puts "\n=*=*=* #{action} Features *=*=*=*"
  puts features.join("\n")
  puts '=-=-=-=-=-=-=-=-=-=-=-=-=-=-=-='
end

# Maps features to line numbers in the YAML file
#
# @param yml_lines [Array<String>] The lines of the YAML file
# @return [Array<Hash>] The mapping of features to line numbers with and without migration
def map_features_to_line_numbers(yml_lines)
  features_with_migration = {}
  features_without_migration = {}
  current_feature = nil

  yml_lines.each_with_index do |line, index|
    stripped_line = line.strip
    current_feature = extract_current_feature(stripped_line, current_feature)
    update_feature_migration_maps(features_with_migration, features_without_migration, stripped_line, current_feature, index)
  end

  [features_with_migration, features_without_migration]
end

# Extracts the current feature from the given line.
#
# If the line is a feature line, it returns the line without the trailing newline character.
# Otherwise, it returns the current feature.
#
# @param line [String] The line to extract the feature from.
# @param current_feature [String] The current feature.
# @return [String] The extracted feature or the current feature.
def extract_current_feature(line, current_feature)
  return line[0..-2] if feature_line?(line)

  current_feature
end

# Updates the feature migration maps based on the provided line, current feature, and index.
#
# @param [Hash] features_with_migration The hash containing features with migration.
# @param [Hash] features_without_migration The hash containing features without migration.
# @param [String] line The line to check for migration.
# @param [String] current_feature The current feature being processed.
# @param [Integer] index The index of the current feature.
def update_feature_migration_maps(features_with_migration, features_without_migration, line, current_feature, index)
  if migration_true?(line)
    features_with_migration[index + 1] = current_feature
  elsif migration_false?(line)
    features_without_migration[index + 1] = current_feature
  end
end

# Checks if a line is a feature line.
#
# A line is considered a feature line if it meets the following conditions:
# - It ends with a colon (:)
# - It does not start with a hyphen (-)
# - It does not contain a colon followed by a space (: )
# - It does not contain the word "owners" (case-insensitive)
#
# @param line [String] The line to check
# @return [Boolean] true if the line is a feature line, false otherwise
def feature_line?(line)
  line.end_with?(':') && !line.start_with?('-') && !line.include?(': ') && !line.downcase.include?('owners')
end

# Checks if the given line contains the migration flag set to true.
#
# @param line [String] the line to check
# @return [Boolean] true if the line contains 'migration:' and 'true', false otherwise
def migration_true?(line)
  line.include?('migration:') && line.include?('true')
end

# Checks if the given line contains the string 'migration:' and 'false'.
#
# @param line [String] the line to check
# @return [Boolean] true if the line contains 'migration:' and 'false', false otherwise
def migration_false?(line)
  line.include?('migration:') && line.include?('false')
end

current_erm_content = ARGV[0]
prestaging_erm_content = ARGV[1]

# Get the lines of the current and prestaging ERM files
current_yml_lines = current_erm_content.lines
prestaging_yml_lines = prestaging_erm_content.lines

# Map features to line numbers in the current ERM file
current_features_line_map = map_features_to_line_numbers(current_yml_lines)
current_features_list_with_migration = current_features_line_map[0].values.uniq

# Map features to line numbers in the prestaging ERM file
prestaging_features_line_map = map_features_to_line_numbers(prestaging_yml_lines)
prestaging_features_list_with_migration = prestaging_features_line_map[0].values.uniq

# Find the added and deleted features with migration
added_features_list_with_migration = current_features_list_with_migration - prestaging_features_list_with_migration
deleted_features_list_with_migration = prestaging_features_list_with_migration - current_features_list_with_migration

# Parse the current and prestaging ERM content into YAML hashes
current_yml_hash = YAML.safe_load(current_erm_content, permitted_classes: [Symbol])
prestaging_yml_hash = YAML.safe_load(prestaging_erm_content, permitted_classes: [Symbol])

# Check for required migration missing features in the added features list
required_migration_missing_features = check_migration_files(added_features_list_with_migration, current_yml_hash, true)

# Check for migration file deletion missing features in the deleted features list
migration_file_deletion_missing_features = check_migration_files(deleted_features_list_with_migration, prestaging_yml_hash, false)

# Call the function to print the added features
print_added_features(added_features_list_with_migration, 'Added')
print_added_features(deleted_features_list_with_migration, 'Deleted')

# Print the required migration missing features
print_added_features(required_migration_missing_features, 'Required Migration Missing for the below')
print_added_features(migration_file_deletion_missing_features, 'Migration File Deletion Missing')

issue_features = required_migration_missing_features + migration_file_deletion_missing_features

# Abort the script if there are migration file related issues
if migration_file_deletion_missing_features.any? || required_migration_missing_features.any?
  abort("\nMigration files related issues detected for the feature#{(issue_features.count > 1) ? 's' : ''} #{issue_features.uniq} in erm.yml file.")
end

puts 'All changed feature flags requiring migration have corresponding migration files.'
