# frozen_string_literal: true

require 'coverage'
require 'simplecov'
require 'crystalball/map_generator/coverage_strategy'
require_relative './coverage_lines_execution_detector'

module Tooling
  module Crystalball
    # Crystalball map generator strategy based on Crystalball::MapGenerator::CoverageStrategy,
    # modified to use Coverage.start(lines: true)
    # This maintains compatibility with SimpleCov on Ruby >= 2.5 with start arguments
    # and SimpleCov.start uses Coverage.start(lines: true) by default
    # See https://github.com/simplecov-ruby/simplecov/blob/v0.22.0/lib/simplecov/configuration.rb#L381
    class CoverageLinesStrategy < ::Crystalball::MapGenerator::CoverageStrategy
      @@example_counter = 0
      def initialize(execution_detector = CoverageLinesExecutionDetector)
        super(execution_detector)
      end

      def after_register
        # We might have started SimpleCov already
        Coverage.start(lines: true) unless SimpleCov.running
      end

      def call(example_map, example)
        before = Coverage.peek_result.dup
        yield example_map, example
        after = Coverage.peek_result.dup
        example_map.push(*execution_detector.detect(before, after))

        # Explicitly nil and GC
        before = nil
        after = nil
      end
    end
  end
end
