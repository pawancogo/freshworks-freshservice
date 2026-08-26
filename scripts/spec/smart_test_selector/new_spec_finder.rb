# frozen_string_literal: true

require 'yaml'
require 'rake'
require 'set'
require_relative 'constants'
require_relative 'file_handler'

module SmartTestSelector
  # NewSpecFinder - Discovers spec files not assigned to any container
  #
  # This script scans the codebase for all *_spec.rb files and compares
  # against the frozen_containers_with_specs.yml to find unmapped specs.
  #
  # Usage:
  #   finder = NewSpecFinder.new
  #   new_specs = finder.execute
  #
  # Returns a hash with three categories:
  #   { unit: [...], integration: [...], regular: [...] }
  class NewSpecFinder
    include SmartTestSelector::Helpers::FileHandler
    include SmartTestSelector::Constants

    # Directories to scan for spec files
    SPEC_DIRECTORIES = [
      'spec/**/*_spec.rb',
      'components/*/spec/**/*_spec.rb',
      'components/*/unit/**/*_spec.rb',
      'components/*/integration_spec/**/*_spec.rb',
      'unit/**/*_spec.rb'
    ].freeze

    # Directories to exclude from scanning
    EXCLUDED_DIRECTORIES = [
      'vendor/**/*',
      'node_modules/**/*'
    ].freeze

    def initialize(frozen_path: FROZEN_CONTAINERS_PATH, output_path: NEW_SPECS_OUTPUT_PATH)
      @frozen_path = frozen_path
      @output_path = output_path
    end

    def execute
      print_header

      frozen_specs = load_frozen_specs

      if frozen_specs.empty?
        puts "WARNING: No specs found in #{@frozen_path}"
        puts "Run 'manage_containers freeze' first to create the frozen file."
        return { unit: [], integration: [], regular: [] }
      end

      puts "  Loaded #{frozen_specs.size} specs from frozen containers"

      all_specs = scan_all_specs
      puts "  Found #{all_specs.size} total spec files in codebase"

      new_specs = all_specs - frozen_specs
      puts "  Found #{new_specs.size} unmapped specs"

      categorized = categorize_specs(new_specs.to_a)
      print_category_summary(categorized)
      write_and_report(categorized, new_specs)

      categorized
    end

    private

    def print_header
      puts '=' * 60
      puts 'NewSpecFinder: Discovering unmapped specs'
      puts '=' * 60
      puts "  Frozen file: #{@frozen_path}"
      puts
    end

    def print_category_summary(categorized)
      puts
      puts 'New specs by category:'
      puts "  Unit specs:        #{categorized[:unit].size}"
      puts "  Integration specs: #{categorized[:integration].size}"
      puts "  Regular specs:     #{categorized[:regular].size}"
    end

    def write_and_report(categorized, new_specs)
      if new_specs.any?
        write_output(categorized)
        puts
        puts "Output written to: #{@output_path}"
      else
        puts
        puts 'No new specs found - all specs are mapped to containers!'
      end
    end

    def load_frozen_specs
      return Set.new unless File.exist?(@frozen_path)

      containers = YAML.load_file(@frozen_path)
      specs = Set.new

      containers.each do |_container_name, config|
        (config['specs'] || []).each do |spec|
          specs.add(normalize_path(spec))
        end
      end

      specs
    end

    def scan_all_specs
      specs = Set.new

      SPEC_DIRECTORIES.each do |pattern|
        FileList.new(pattern).each do |file|
          # Skip excluded directories
          next if excluded?(file)

          specs.add(normalize_path(file))
        end
      end

      specs
    end

    def excluded?(file)
      EXCLUDED_DIRECTORIES.any? do |pattern|
        File.fnmatch?(pattern, file, File::FNM_PATHNAME)
      end
    end

    def categorize_specs(specs)
      result = { unit: [], integration: [], regular: [] }

      specs.each do |spec|
        category = determine_category(spec)
        result[category] << spec
      end

      # Sort each category
      result.each_value(&:sort!)

      result
    end

    def determine_category(spec)
      # Check if it's a unit spec
      UNIT_SPEC_PATTERNS.each do |pattern|
        return :unit if File.fnmatch?(pattern, spec, File::FNM_PATHNAME)
      end

      # Check if it's an integration spec
      INTEGRATION_SPEC_PATTERNS.each do |pattern|
        return :integration if File.fnmatch?(pattern, spec, File::FNM_PATHNAME)
      end

      # Default to regular spec
      :regular
    end

    def normalize_path(path)
      path.sub(%r{^\./}, '')
    end

    def write_output(categorized)
      FileUtils.mkdir_p(File.dirname(@output_path))

      File.open(@output_path, 'w') do |file|
        file.write("# New unmapped specs found at #{Time.now.utc.iso8601}\n")
        file.write("# Run 'manage_containers optimize' to group these into containers\n\n")
        write_category(file, 'Unit', categorized[:unit])
        write_category(file, 'Integration', categorized[:integration])
        write_category(file, 'Regular', categorized[:regular])
      end
    end

    def write_category(file, label, specs)
      file.write("\n# #{label} specs (#{specs.size}):\n")
      specs.each { |spec| file.write("#{spec}\n") }
    end
  end
end
