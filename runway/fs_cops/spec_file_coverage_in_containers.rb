# frozen_string_literal: true

require 'pathname'
require 'yaml'

module Runway
  module FsCops
    class SpecFileCoverageInContainers < RuboCop::Cop::Base
      MSG = 'The new spec file is not added in the spec/containers_with_specs.yml. Add a matching pattern under specs or update the container mapping.'.freeze
      DEFAULT_MAPPING_FILE = 'spec/containers_with_specs.yml'.freeze
      SPEC_FILE_REGEX = /_spec\.rb\z/.freeze

      def on_new_investigation
        return unless spec_file?
        return if covered_by_container?

        add_offense(offense_range, message: MSG)
      end

      private

      def spec_file?
        relative_path.match?(SPEC_FILE_REGEX)
      end

      def covered_by_container?
        entries.any? { |entry| covered_by_entry?(entry) }
      end

      def covered_by_entry?(entry)
        specs = Array(entry['specs'])
        excludes = Array(entry['exclude'])
        return false if specs.empty?

        matched = specs.any? { |pattern| pattern_match?(pattern) }
        return false unless matched

        excludes.none? { |pattern| pattern_match?(pattern) }
      end

      def pattern_match?(pattern)
        normalized_pattern = normalize_pattern(pattern.to_s)
        return false if normalized_pattern.empty?

        File.fnmatch?(normalized_pattern, relative_path, File::FNM_PATHNAME | File::FNM_EXTGLOB)
      end

      def offense_range
        ast_node = processed_source.ast
        return ast_node if ast_node

        Parser::Source::Range.new(processed_source.buffer, 0, [processed_source.buffer.source.length, 1].max)
      end

      def relative_path
        path = processed_source.file_path.to_s

        @relative_path ||= begin
          if path.empty?
            ''
          else
            absolute_path = Pathname.new(path)
            absolute_path = absolute_path.absolute? ? absolute_path : absolute_path.expand_path
            workspace_path = Pathname.new(Dir.pwd).expand_path
            normalize_relative_path(absolute_path.relative_path_from(workspace_path).to_s)
          end
        rescue ArgumentError
          normalize_relative_path(path)
        end
      end

      def normalize_relative_path(path)
        path
          .tr('\\', '/')
          .sub(%r{\A\./}, '')
      end

      def normalize_pattern(path)
        normalize_relative_path(path).sub(%r{\A/+}, '')
      end

      def entries
        @entries ||= begin
          parsed = YAML.safe_load(File.read(mapping_file_path), aliases: true)
          parsed.is_a?(Hash) ? parsed.values.select { |value| value.is_a?(Hash) } : []
        rescue Errno::ENOENT
          warn "[SpecFileCoverageInContainers] Mapping file not found: #{mapping_file_path}"
          []
        rescue Psych::SyntaxError => e
          warn "[SpecFileCoverageInContainers] YAML parse error in #{mapping_file_path}: #{e.message}"
          []
        end
      end

      def mapping_file_path
        File.join(Dir.pwd, cop_config.fetch('MappingFile', DEFAULT_MAPPING_FILE))
      end
    end
  end
end
