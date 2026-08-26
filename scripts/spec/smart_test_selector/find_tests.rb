# frozen_string_literal: true

require 'test_file_finder'
require_relative 'file_handler'

module SmartTestSelector
  class FindTests
    include SmartTestSelector::Helpers::FileHandler
    def initialize(changed_files_pathname, predictive_tests_pathname, modified_spec_pathname)
      @predictive_tests_pathname = predictive_tests_pathname
      @changed_files             = read_array_from_file(changed_files_pathname)
      @modified_spec_path        = read_array_from_file(modified_spec_pathname)
    end

    def execute
      tff = TestFileFinder::FileFinder.new(paths: changed_files).tap do |file_finder|
        file_finder.use TestFileFinder::MappingStrategies::DirectMatching.load_json(
          ENV['RSPEC_TESTS_MAPPING_PATH']
        )
      end
      test_files = (tff.test_files + @modified_spec_path).uniq
      write_array_to_file(predictive_tests_pathname, test_files)
    end

    private

    attr_reader :changed_files, :predictive_tests_pathname
  end
end
