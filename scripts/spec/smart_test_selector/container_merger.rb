# frozen_string_literal: true

require 'yaml'
require 'fileutils'
require_relative 'constants'
require_relative 'file_handler'

module SmartTestSelector
  # ContainerMerger - Merges container changes into frozen_containers_with_specs.yml
  #
  # This handles two types of changes:
  # 1. New containers - appended to the frozen file
  # 2. Additions to existing containers - specs added to existing container definitions
  #
  # Usage:
  #   merger = ContainerMerger.new
  #   merger.execute(optimizer_result)
  #   # optimizer_result = { new_containers: {...}, existing_container_additions: {...} }
  class ContainerMerger
    include SmartTestSelector::Helpers::FileHandler
    include SmartTestSelector::Constants

    def initialize(frozen_path: FROZEN_CONTAINERS_PATH, input_path: NEW_CONTAINERS_OUTPUT_PATH)
      @frozen_path = frozen_path
      @input_path = input_path
    end

    # Execute merge with optimizer result (hash with :new_containers and :existing_container_additions)
    # Also supports legacy format (just a hash of containers)
    def execute(optimizer_result)
      print_header

      new_containers, existing_additions = parse_optimizer_result(optimizer_result)

      return false if no_changes?(new_containers, existing_additions)
      return false unless frozen_file_exists?

      existing_containers = YAML.load_file(@frozen_path)
      puts "  Existing containers: #{existing_containers.size}"

      return false if naming_conflicts?(new_containers, existing_containers)

      additions_count = apply_existing_additions(existing_containers, existing_additions)
      merged_containers = existing_containers.merge(new_containers)

      finalize_merge(merged_containers, new_containers.size, additions_count)
      true
    end

    def execute_from_file
      puts "Loading container changes from: #{@input_path}"

      unless File.exist?(@input_path)
        puts "ERROR: Input file not found: #{@input_path}"
        puts "Run 'manage_containers optimize' first to generate container changes."
        return false
      end

      # File format only contains new containers (additions are inline in the merge)
      new_containers = YAML.load_file(@input_path)
      execute({ new_containers: new_containers, existing_container_additions: {} })
    end

    private

    def print_header
      puts '=' * 60
      puts 'ContainerMerger: Merging container changes'
      puts '=' * 60
      puts "  Frozen file: #{@frozen_path}"
      puts
    end

    def parse_optimizer_result(optimizer_result)
      if optimizer_result.is_a?(Hash) && optimizer_result.key?(:new_containers)
        [optimizer_result[:new_containers] || {}, optimizer_result[:existing_container_additions] || {}]
      else
        [optimizer_result || {}, {}]
      end
    end

    def no_changes?(new_containers, existing_additions)
      return false unless new_containers.empty? && existing_additions.empty?

      puts 'No changes to merge!'
      true
    end

    def frozen_file_exists?
      return true if File.exist?(@frozen_path)

      puts "ERROR: Frozen file not found: #{@frozen_path}"
      puts "Run 'manage_containers freeze' first to create the frozen file."
      false
    end

    def naming_conflicts?(new_containers, existing_containers)
      conflicts = new_containers.keys & existing_containers.keys
      return false if conflicts.empty?

      puts 'ERROR: Container name conflicts detected:'
      conflicts.each { |name| puts "  - #{name}" }
      puts 'Please rename the conflicting containers and try again.'
      true
    end

    def apply_existing_additions(existing_containers, existing_additions)
      additions_count = 0
      existing_additions.each do |container_name, specs_to_add|
        if existing_containers.key?(container_name)
          existing_specs = existing_containers[container_name]['specs'] || []
          existing_containers[container_name]['specs'] = (existing_specs + specs_to_add).uniq.sort
          additions_count += specs_to_add.size
          puts "  Added #{specs_to_add.size} specs to #{container_name}"
        else
          puts "  WARNING: Container #{container_name} not found, skipping additions"
        end
      end
      additions_count
    end

    def finalize_merge(merged_containers, new_count, additions_count)
      print_summary(new_count, additions_count, merged_containers.size)
      backup_frozen_file
      write_frozen_yaml(merged_containers)
      print_success
      cleanup_temp_files
    end

    def print_summary(new_count, additions_count, total_count)
      puts
      puts '  Summary:'
      puts "    New containers added: #{new_count}"
      puts "    Specs added to existing containers: #{additions_count}"
      puts "    Total containers after merge: #{total_count}"
    end

    def backup_frozen_file
      backup_path = "#{@frozen_path}.backup.#{Time.now.utc.strftime('%Y%m%d%H%M%S')}"
      FileUtils.cp(@frozen_path, backup_path)
      puts "  Backup created: #{backup_path}"
    end

    def print_success
      puts
      puts 'SUCCESS: Applied all changes'
      puts "  Updated: #{@frozen_path}"
    end

    def write_frozen_yaml(containers)
      File.open(@frozen_path, 'w') do |file|
        file.write("# frozen_containers_with_specs.yml\n")
        file.write("# Generated by SpecExpander - DO NOT add glob patterns\n")
        file.write("# All paths must be explicit file paths\n")
        file.write("# Last updated: #{Time.now.utc.iso8601}\n")
        file.write("---\n")

        containers.each do |container_name, config|
          file.write("#{container_name}:\n")
          parallel_tests_workers = config['parallel_tests_workers'] || config[:parallel_tests_workers]
          file.write("  parallel_tests_workers: #{parallel_tests_workers}\n") if parallel_tests_workers

          file.write("  specs:\n")

          specs = config['specs'] || config[:specs] || []
          specs.each do |spec|
            file.write("    - \"#{spec}\"\n")
          end

          parallel_count = config['parallel_count'] || config[:parallel_count]
          file.write("  parallel_count: #{parallel_count}\n") if parallel_count
        end
      end
    end

    def cleanup_temp_files
      # Clean up temporary files
      [NEW_SPECS_OUTPUT_PATH, NEW_CONTAINERS_OUTPUT_PATH].each do |path|
        if File.exist?(path)
          FileUtils.rm(path)
          puts "  Cleaned up: #{path}"
        end
      end
    end
  end
end
