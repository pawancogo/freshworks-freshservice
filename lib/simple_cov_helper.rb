# frozen_string_literal: true

require 'json'

# SimpleCov Helper Module
# Provides utilities for conditionally enabling/disabling SimpleCov based on environment variables
module SimpleCovHelper
  class << self
    # Check if SimpleCov should be enabled
    # @return [Boolean] true if SimpleCov should be loaded and configured
    def enabled?
      ENV['DISABLE_SIMPLECOV'] != 'true' && ENV['DISABLE_SIMPLECOV'] != '1'
    end

    # Conditionally require SimpleCov and related gems
    # @param additional_gems [Array<String>] additional SimpleCov-related gems to require
    # @return [Boolean] true if gems were loaded, false otherwise
    def require_simplecov(*additional_gems)
      return false unless enabled?

      require 'simplecov'
      require 'simplecov-json'

      additional_gems.each do |gem|
        require gem
      rescue LoadError => e
        warn "Warning: Could not load #{gem}: #{e.message}"
      end

      true
    end

    # Get coverage directory with fallback
    # @param base_dir [String] base directory for coverage
    # @return [String] coverage directory path
    def coverage_dir(base_dir = 'tmp/coverage')
      env_dir = ENV['COVERAGE_DIR']
      return env_dir if env_dir

      # parallel_tests compatibility: each worker MUST write to its own directory
      # so that coverage data is not overwritten. We use tmp/coverage_worker_N.
      if ENV.key?('TEST_ENV_NUMBER')
        worker_num = ENV['TEST_ENV_NUMBER'].empty? ? 1 : ENV['TEST_ENV_NUMBER']
        "tmp/coverage_worker_#{worker_num}"
      else
        base_dir
      end
    end

    # Find the first coverage-relevant Ruby file in a diff.
    # Coverage-relevant means a non-spec Ruby file.
    #
    # @param diff_files [Array<String>, String, nil]
    # @return [String, nil]
    def coverage_relevant_file(diff_files)
      normalize_diff_files(diff_files).find do |path|
        path.end_with?('.rb') && !path.start_with?('spec/') && !path.include?('/spec/')
      end
    end

    # Determine whether coverage should run for the current build context.
    #
    # @param disable_coverage [Boolean]
    # @param branch [String, nil]
    # @param diff_files [Array<String>, String, nil]
    # @return [Hash]
    def coverage_decision(disable_coverage:, branch:, diff_files:)
      relevant_file = coverage_relevant_file(diff_files)

      if disable_coverage
        { enabled: false, reason: 'disabled_by_param', coverage_relevant_file: relevant_file }
      elsif branch.to_s == 'prestaging'
        { enabled: true, reason: 'prestaging', coverage_relevant_file: relevant_file }
      elsif relevant_file
        { enabled: true, reason: 'coverage_relevant_change', coverage_relevant_file: relevant_file }
      else
        { enabled: false, reason: 'no_coverage_relevant_changes', coverage_relevant_file: nil }
      end
    end

    # Load filter files from a directory
    # @param filter_dir [String] directory containing filter files
    # @return [void]
    def load_filters(filter_dir)
      Dir[File.expand_path(File.join(filter_dir, '*.rb'))].each do |filter_file|
        require filter_file
      rescue LoadError => e
        warn "Warning: Could not load filter file #{filter_file}: #{e.message}"
      end
    end

    # Setup SimpleCov with conditional loading
    # @param config_type [Symbol] type of configuration (:main, :api, :unit)
    # @param skip_message [String] message to display when skipped
    # @param additional_gems [Array<String>] additional gems to require
    # @return [Boolean] true if setup completed, false if skipped
    def setup(config_type = :main, skip_message: nil, additional_gems: [])
      unless enabled?
        $stdout.puts skip_message || "SimpleCov is disabled via DISABLE_SIMPLECOV=true. Skipping coverage setup."
        return false
      end

      require_simplecov(*additional_gems)

      # Load configuration based on type
      case config_type
      when :main
        setup_main_config
      when :api
        setup_api_config
      when :unit
        setup_unit_config
      end

      true
    end

    private

    def normalize_diff_files(diff_files)
      case diff_files
      when nil
        []
      when String
        diff_files.split("\n").map(&:strip).reject(&:empty?)
      else
        Array(diff_files).map(&:to_s).map(&:strip).reject(&:empty?)
      end
    end

    # Setup main test configuration (squad-based groups)
    def setup_main_config
      load_filters(File.dirname(__FILE__) + '/../spec/filters')

      load_squad_configs = YAML.load_file("#{ROOT}/coverage.yml")['squads'] rescue {}

      SimpleCov.start do
        add_filter 'spec/'
        add_filter 'config/'
        add_filter 'vendor/'
        add_filter ItilFilter.new({}) if defined?(ItilFilter)
        enable_coverage :branch

        load_squad_configs.each do |_k, v|
          file_pattern = v['files'] ? Regexp.union(v['files']).source : nil
          combined_pattern = [v['regex'], file_pattern].compact.join('|')
          compiled_regex = Regexp.new(combined_pattern)

          add_group v['display_name'] do |file|
            file.filename =~ compiled_regex
          end
        end
      end

      SimpleCov.coverage_dir coverage_dir

      require './spec/crystalball_env'
      CrystalballEnv.start!

      SimpleCov.formatter = SimpleCov::Formatter::MultiFormatter.new([
        SimpleCov::Formatter::HTMLFormatter,
        SimpleCov::Formatter::JSONFormatter
      ])
    end

    # Setup API-focused configuration
    def setup_api_config
      load_filters('./spec/filters')

      api_root = File.expand_path('../../../', __FILE__)

      SimpleCov.start do
        add_filter 'app/controllers/subscription_admin'
        add_filter ItilFilter.new({}) if defined?(ItilFilter)
        add_filter SimpleCov::StringFilter.new("^((?!#{api_root}/(api|lib|app|components)/).)*$")

        add_group 'api', 'api/'
        add_group 'apiconcerns', 'api/app/controllers/concerns'
        add_group 'apivalidations', 'api/app/controllers/validations'
        add_group 'apicontrollers', 'api/app/controllers'
        add_group 'apilib', 'api/lib'
        enable_coverage :branch
      end

      SimpleCov.coverage_dir coverage_dir

      SimpleCov.formatter = SimpleCov::Formatter::MultiFormatter.new([
        SimpleCov::Formatter::HTMLFormatter,
        SimpleCov::Formatter::JSONFormatter
      ])
    end

    # Setup unit test configuration
    def setup_unit_config
      SimpleCov.start do
        add_filter 'spec/'
        add_filter 'config/'
        add_filter 'vendor/'
        enable_coverage :branch

        SimpleCov.at_exit do
          SimpleCov.result.format!
        end
      end

      SimpleCov.coverage_dir coverage_dir
      SimpleCov.formatter = SimpleCov::Formatter::MultiFormatter.new([
        SimpleCov::Formatter::HTMLFormatter,
        SimpleCov::Formatter::JSONFormatter,
      ])
    end
  end
end
