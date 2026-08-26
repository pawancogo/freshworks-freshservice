# frozen_string_literal: true

require 'yaml'
require_relative 'constants'
require_relative 'file_handler'
require_relative 'execution_time_fetcher'
require_relative 'new_spec_finder'

module SmartTestSelector
  # ContainerOptimizer - Groups new specs into time-balanced containers
  #
  # This takes a list of unmapped specs and groups them into containers
  # targeting a specific execution time per container.
  #
  # Unit, integration, and regular specs are grouped separately.
  #
  # Respects MAX_TOTAL_CONTAINERS limit. If the limit would be exceeded,
  # new specs are distributed to existing containers instead.
  #
  # Usage:
  #   optimizer = ContainerOptimizer.new(branch: 'prestaging')
  #   result = optimizer.execute(categorized_specs)
  #   # Returns: { new_containers: {...}, existing_container_additions: {...} }
  class ContainerOptimizer
    include SmartTestSelector::Constants

    def initialize(branch: nil)
      @branch = branch || FALLBACK_BRANCH
      @timing_data = nil
      @existing_containers = {}
    end

    def execute(categorized_specs = nil)
      print_execute_header
      load_existing_containers
      load_timing_data
      categorized_specs = find_specs_if_needed(categorized_specs)

      total_specs = count_total_specs(categorized_specs)
      if total_specs.zero?
        puts 'No new specs to optimize!'
        return { new_containers: {}, existing_container_additions: {} }
      end

      available_slots = print_slot_info
      new_containers, existing_container_additions = optimize_all_categories(categorized_specs, available_slots)
      print_execute_summary(new_containers, existing_container_additions)
      write_output(new_containers, existing_container_additions)

      { new_containers: new_containers, existing_container_additions: existing_container_additions }
    end

    private

    def print_execute_header
      puts '=' * 60
      puts 'ContainerOptimizer: Grouping specs by execution time'
      puts '=' * 60
      puts "  Target time per container: #{TARGET_CONTAINER_TIME_SECONDS}s (#{TARGET_CONTAINER_TIME_SECONDS / 60} min)"
      puts "  Default spec time: #{DEFAULT_SPEC_TIME_SECONDS}s"
      puts "  Large spec threshold: #{LARGE_SPEC_THRESHOLD_SECONDS}s"
      puts "  Max total containers: #{MAX_TOTAL_CONTAINERS}"
      puts
    end

    def load_timing_data
      fetcher = ExecutionTimeFetcher.new(branch: @branch)
      @timing_data = fetcher.execute
    end

    def find_specs_if_needed(categorized_specs)
      return categorized_specs if categorized_specs

      finder = NewSpecFinder.new
      finder.execute
    end

    def count_total_specs(categorized_specs)
      categorized_specs[:unit].size +
        categorized_specs[:integration].size +
        categorized_specs[:regular].size
    end

    def print_slot_info
      existing_count = @existing_containers.size
      available_slots = MAX_TOTAL_CONTAINERS - existing_count
      puts "  Existing containers: #{existing_count}"
      puts "  Available slots for new containers: #{available_slots}"
      puts
      available_slots
    end

    def optimize_all_categories(categorized_specs, available_slots)
      new_containers = {}
      existing_container_additions = {}

      available_slots = optimize_unit_specs(categorized_specs, available_slots, new_containers, existing_container_additions)
      available_slots = optimize_integration_specs(categorized_specs, available_slots, new_containers, existing_container_additions)
      optimize_regular_specs(categorized_specs, available_slots, new_containers, existing_container_additions)

      [new_containers, existing_container_additions]
    end

    def optimize_unit_specs(categorized_specs, available_slots, new_containers, existing_container_additions)
      puts
      puts 'Optimizing unit specs...'
      if SPLIT_UNIT_SPECS_INTO_SUBGROUPS
        puts '  Strategy: Split into time-optimized subgroups'
        unit_result = optimize_category_with_limit(categorized_specs[:unit], UNIT_CONTAINER_PREFIX, available_slots)
        new_containers.merge!(unit_result[:new_containers])
        existing_container_additions.merge!(unit_result[:existing_additions])
        available_slots -= unit_result[:new_containers].size
      else
        puts '  Strategy: Add to existing unit containers (no splitting)'
        existing_container_additions.merge!(add_to_existing_containers(categorized_specs[:unit], UNIT_CONTAINER_PREFIX))
      end
      available_slots
    end

    def optimize_integration_specs(categorized_specs, available_slots, new_containers, existing_container_additions)
      puts
      puts 'Optimizing integration specs...'
      if SPLIT_INTEGRATION_SPECS_INTO_SUBGROUPS
        puts '  Strategy: Split into time-optimized subgroups'
        integration_result = optimize_category_with_limit(categorized_specs[:integration], INTEGRATION_CONTAINER_PREFIX, available_slots)
        new_containers.merge!(integration_result[:new_containers])
        existing_container_additions.merge!(integration_result[:existing_additions])
        available_slots -= integration_result[:new_containers].size
      else
        puts '  Strategy: Add to existing integration containers (no splitting)'
        existing_container_additions.merge!(add_to_existing_containers(categorized_specs[:integration], INTEGRATION_CONTAINER_PREFIX))
      end
      available_slots
    end

    def optimize_regular_specs(categorized_specs, available_slots, new_containers, existing_container_additions)
      puts
      puts 'Optimizing regular specs...'
      regular_result = optimize_category_with_limit(categorized_specs[:regular], CONTAINER_NAME_PREFIX, available_slots)
      new_containers.merge!(regular_result[:new_containers])
      existing_container_additions.merge!(regular_result[:existing_additions])
    end

    def print_execute_summary(new_containers, existing_container_additions)
      puts
      puts '=' * 60
      puts 'Optimization complete!'
      puts "  New containers created: #{new_containers.size}"
      new_containers.each do |name, config|
        total_time = config['specs'].sum { |s| get_spec_time(s) }
        puts "    #{name}: #{config['specs'].size} specs, ~#{total_time.round(1)}s"
      end

      if existing_container_additions.any?
        total_additions = existing_container_additions.values.sum(&:size)
        puts "  Specs added to existing containers: #{total_additions}"
        existing_container_additions.each do |name, specs|
          puts "    #{name}: +#{specs.size} specs"
        end
      end

      final_count = @existing_containers.size + new_containers.size
      puts "  Final container count: #{final_count}/#{MAX_TOTAL_CONTAINERS}"
    end

    def load_existing_containers
      frozen_path = FROZEN_CONTAINERS_PATH
      if File.exist?(frozen_path)
        @existing_containers = YAML.load_file(frozen_path) || {}
        puts "  Loaded #{@existing_containers.size} existing containers from #{frozen_path}"
      else
        @existing_containers = {}
        puts '  No existing frozen file found'
      end
    end

    def optimize_category_with_limit(specs, prefix, available_slots)
      result = { new_containers: {}, existing_additions: {} }
      return result if specs.empty?

      specs_with_time = prepare_specs_with_time(specs, prefix)
      large_specs, normal_specs = specs_with_time.partition { |_spec, raw_time, _bt| raw_time > LARGE_SPEC_THRESHOLD_SECONDS }
      bins = build_initial_bins(prefix)
      new_container_count = place_all_specs(large_specs + normal_specs, bins, available_slots)
      collect_bin_results(bins, prefix, result, new_container_count, available_slots)

      result
    end

    def prepare_specs_with_time(specs, prefix)
      specs_with_time = specs.map do |spec|
        raw_time = get_spec_time(spec)
        [spec, raw_time, balancing_spec_time(spec, prefix)]
      end
      specs_with_time.sort_by! { |_spec, _raw_time, balancing_time| -balancing_time }
      specs_with_time
    end

    def build_initial_bins(prefix)
      matching_containers = find_matching_containers_for_distribution(prefix)
      matching_containers.map do |name|
        existing_specs = @existing_containers[name]['specs'] || []
        current_time = existing_specs.sum { |spec| balancing_spec_time(spec, prefix) }
        { name: name, existing: true, specs: [], total_time: current_time }
      end
    end

    def place_all_specs(all_specs, bins, available_slots)
      new_container_count = 0

      all_specs.each do |spec, raw_time, balancing_time|
        placed = place_spec(spec, raw_time, balancing_time, bins, new_container_count, available_slots)
        new_container_count += 1 if placed == :new_bin
      end

      new_container_count
    end

    def place_spec(spec, raw_time, balancing_time, bins, new_container_count, available_slots)
      if raw_time > LARGE_SPEC_THRESHOLD_SECONDS && new_container_count < available_slots
        bins << { name: nil, existing: false, specs: [spec], total_time: balancing_time }
        return :new_bin
      end

      return :existing if raw_time <= LARGE_SPEC_THRESHOLD_SECONDS && place_in_existing_bin(spec, balancing_time, bins)

      if raw_time <= LARGE_SPEC_THRESHOLD_SECONDS && new_container_count < available_slots
        bins << { name: nil, existing: false, specs: [spec], total_time: balancing_time }
        return :new_bin
      end

      place_in_fallback_bin(spec, balancing_time, bins)
      :fallback
    end

    def place_in_existing_bin(spec, balancing_time, bins)
      eligible_bins = bins.select { |b| b[:total_time] + balancing_time <= TARGET_CONTAINER_TIME_SECONDS }
      target_bin = eligible_bins.min_by { |b| b[:total_time] }
      return false unless target_bin

      target_bin[:specs] << spec
      target_bin[:total_time] += balancing_time
      true
    end

    def place_in_fallback_bin(spec, balancing_time, bins)
      existing_bins = bins.select { |b| b[:existing] }
      if existing_bins.any?
        target_bin = existing_bins.min_by { |b| b[:total_time] }
      else
        new_bins = bins.select { |b| !b[:existing] }
        if new_bins.any?
          target_bin = new_bins.min_by { |b| b[:total_time] }
        else
          puts "  ⚠️  WARNING: Cannot place spec #{spec} - no containers available!"
          return
        end
      end
      target_bin[:specs] << spec
      target_bin[:total_time] += balancing_time
    end

    def collect_bin_results(bins, prefix, result, _new_container_count, _available_slots)
      next_index = compute_next_index(prefix)
      inherited_metadata = container_metadata_for_prefix(prefix)

      bins.each do |bin|
        next if bin[:specs].empty?

        if bin[:existing]
          result[:existing_additions][bin[:name]] = bin[:specs]
          puts "  Adding #{bin[:specs].size} specs to #{bin[:name]} (new total: ~#{bin[:total_time].round(1)}s)"
        else
          container_name = format("#{prefix}%03d", next_index)
          container_config = build_container_config(inherited_metadata, bin)
          result[:new_containers][container_name] = container_config
          puts "  #{container_name}: #{bin[:specs].size} specs (~#{bin[:total_time].round(1)}s)"
          next_index += 1
        end
      end

      if result[:new_containers].empty? && result[:existing_additions].any?
        puts '  All specs fit into existing containers - no new containers needed'
      end
    end

    def compute_next_index(prefix)
      existing_indices = @existing_containers.keys
        .filter_map { |name| name.gsub(prefix, '').to_i if name.start_with?(prefix) }
      (existing_indices.max || 0) + 1
    end

    def build_container_config(inherited_metadata, bin)
      container_config = inherited_metadata.merge('specs' => bin[:specs].sort)
      if container_config['specs'].size == 1 && !container_config.key?('parallel_tests_workers')
        container_config['parallel_tests_workers'] = AUTO_TRACKED_SINGLE_FILE_PARALLEL_TESTS_WORKERS
      end
      container_config
    end

    def create_bins(large_specs, normal_specs)
      bins = []

      large_specs.each do |spec, time|
        bins << { specs: [spec], total_time: time }
      end

      normal_specs.each do |spec, time|
        placed = false
        bins.each do |bin|
          next if bin[:total_time] > LARGE_SPEC_THRESHOLD_SECONDS

          if bin[:total_time] + time <= TARGET_CONTAINER_TIME_SECONDS
            bin[:specs] << spec
            bin[:total_time] += time
            placed = true
            break
          end
        end

        bins << { specs: [spec], total_time: time } unless placed
      end

      bins
    end

    def bins_to_containers(bins, prefix)
      containers = {}

      existing_indices = @existing_containers.keys
        .filter_map { |name| name.gsub(prefix, '').to_i if name.start_with?(prefix) }

      container_index = (existing_indices.max || 0) + 1

      bins.each do |bin|
        container_name = format("#{prefix}%03d", container_index)
        containers[container_name] = { 'specs' => bin[:specs].sort }
        puts "  #{container_name}: #{bin[:specs].size} specs (~#{bin[:total_time].round(1)}s)"
        container_index += 1
      end

      containers
    end

    def distribute_to_existing(specs, prefix)
      additions = {}
      return additions if specs.empty?

      matching_containers = find_matching_containers_for_distribution(prefix)

      if matching_containers.empty?
        print_no_containers_warning(specs, prefix)
        return additions
      end

      container_times = build_container_times(matching_containers, prefix)

      specs.each do |spec|
        spec_time = balancing_spec_time(spec, prefix)
        target = container_times.min_by { |c| c[:time] }
        additions[target[:name]] ||= []
        additions[target[:name]] << spec
        target[:time] += spec_time
      end

      additions
    end

    def print_no_containers_warning(specs, prefix)
      puts "  ⚠️  WARNING: No suitable existing containers found for #{specs.size} specs"
      if prefix == CONTAINER_NAME_PREFIX
        puts "      Only #{CONTAINER_NAME_PREFIX}* containers are eligible for overflow specs."
        puts "      Create a new #{CONTAINER_NAME_PREFIX}* container or increase MAX_TOTAL_CONTAINERS."
      end
      puts '      These specs will NOT be included in the test run!'
    end

    def build_container_times(matching_containers, prefix)
      matching_containers.map do |name|
        existing_specs = @existing_containers[name]['specs'] || []
        time = existing_specs.sum { |spec| balancing_spec_time(spec, prefix) }
        { name: name, time: time }
      end
    end

    def find_matching_containers_for_distribution(prefix)
      base_name = prefix.chomp('_')

      case prefix
      when UNIT_CONTAINER_PREFIX
        @existing_containers.keys.select { |name| name == base_name || name.start_with?(UNIT_CONTAINER_PREFIX) }
      when INTEGRATION_CONTAINER_PREFIX
        @existing_containers.keys.select { |name| name == base_name || name.start_with?(INTEGRATION_CONTAINER_PREFIX) }
      else
        @existing_containers.keys.select { |name| name.start_with?(CONTAINER_NAME_PREFIX) }
      end
    end

    def add_to_existing_containers(specs, prefix)
      additions = {}
      return additions if specs.empty?

      matching_containers = find_matching_containers_for_distribution(prefix)

      if matching_containers.empty?
        puts "  ⚠️  WARNING: No existing #{prefix} containers found!"
        puts "      #{specs.size} specs will NOT be included in the test run!"
        puts "      Consider enabling SPLIT_#{prefix.upcase.chomp('_')}S_INTO_SUBGROUPS or creating a container manually."
        return additions
      end

      container_times = build_container_times(matching_containers, prefix)

      specs.each do |spec|
        spec_time = balancing_spec_time(spec, prefix)
        target = container_times.min_by { |c| c[:time] }
        additions[target[:name]] ||= []
        additions[target[:name]] << spec
        target[:time] += spec_time
      end

      additions.each do |container_name, container_specs|
        puts "  Adding #{container_specs.size} specs to #{container_name}"
      end

      additions
    end

    def get_spec_time(spec_path)
      ExecutionTimeFetcher.get_time(@timing_data, spec_path, default: DEFAULT_SPEC_TIME_SECONDS)
    end

    def balancing_spec_time(spec_path, prefix)
      get_spec_time(spec_path) + per_file_overhead_seconds(prefix)
    end

    def per_file_overhead_seconds(prefix)
      (prefix == CONTAINER_NAME_PREFIX) ? REGULAR_SPEC_FILE_OVERHEAD_SECONDS : 0
    end

    def container_metadata_for_prefix(prefix)
      sample_container_name = find_matching_containers_for_distribution(prefix).first
      return {} unless sample_container_name

      sample_config = @existing_containers[sample_container_name] || {}
      metadata = {}
      metadata['parallel_tests_workers'] = sample_config['parallel_tests_workers'] if sample_config.key?('parallel_tests_workers')
      metadata
    end

    def write_output(new_containers, existing_additions)
      return if new_containers.empty? && existing_additions.empty?

      output_path = NEW_CONTAINERS_OUTPUT_PATH
      FileUtils.mkdir_p(File.dirname(output_path))

      File.open(output_path, 'w') do |file|
        file.write("# Container changes generated at #{Time.now.utc.iso8601}\n")
        file.write("# Run 'manage_containers merge' to apply these changes\n")
        file.write("---\n")

        write_new_containers_section(file, new_containers)
        write_existing_additions_section(file, existing_additions)
      end

      puts
      puts "Output written to: #{output_path}"
    end

    def write_new_containers_section(file, new_containers)
      return unless new_containers.any?

      file.write("# New containers:\n")
      new_containers.each do |container_name, config|
        file.write("#{container_name}:\n")
        file.write("  parallel_tests_workers: #{config['parallel_tests_workers']}\n") if config['parallel_tests_workers']
        file.write("  parallel_count: #{config['parallel_count']}\n") if config['parallel_count']
        file.write("  specs:\n")
        config['specs'].each do |spec|
          file.write("    - \"#{spec}\"\n")
        end
      end
    end

    def write_existing_additions_section(file, existing_additions)
      return unless existing_additions.any?

      file.write("\n# Additions to existing containers:\n")
      file.write("# (These will be appended to the existing specs)\n")
      existing_additions.each do |container_name, specs|
        file.write("# #{container_name}:\n")
        file.write("#   additional_specs:\n")
        specs.each do |spec|
          file.write("#     - \"#{spec}\"\n")
        end
      end
    end
  end
end
