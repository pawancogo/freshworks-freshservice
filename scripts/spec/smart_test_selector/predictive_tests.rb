# frozen_string_literal: true

require_relative 'find_tests'
require 'active_support/core_ext/object/blank'

module SmartTestSelector
  class PredictiveTests
    REQUIRED_ENV_VARIABLES = %w[
      RSPEC_CHANGED_FILES_PATH
      RSPEC_TESTS_MAPPING_PATH
      RSPEC_MATCHING_TESTS_PATH
      RSPEC_MODIFIED_SPEC_PATH
    ].freeze

    def initialize
      missing_env_variables = REQUIRED_ENV_VARIABLES.select { |key| ENV[key.to_s].blank? }
      raise "[predictive tests] Missing ENV variable(s): #{missing_env_variables.join(',')}." unless missing_env_variables.empty?
      @rspec_matching_tests_path           = ENV['RSPEC_MATCHING_TESTS_PATH']
      @rspec_changed_files_path            = ENV['RSPEC_CHANGED_FILES_PATH']
      @rspec_modified_spec_path            = ENV['RSPEC_MODIFIED_SPEC_PATH']
    end

    def execute
      puts "rspec_matching_tests_path #{rspec_matching_tests_path}"

      SmartTestSelector::FindTests.new(rspec_changed_files_path, rspec_matching_tests_path, rspec_modified_spec_path).execute
    end

    private

    attr_reader :rspec_matching_tests_path, :rspec_changed_files_path, :rspec_modified_spec_path
  end
end
