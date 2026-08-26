# frozen_string_literal: true

require 'yaml'
require 'pathname'
require 'active_support/core_ext/object/blank'
require_relative 'file_handler'

module SmartTestSelector
  class ContainerMapGenerator
    include SmartTestSelector::Helpers::FileHandler
    DEFAULT_CONTAINERS_CONFIG_PATH = 'spec/containers_with_specs.yml'

    REQUIRED_ENV_VARIABLES = %w[
      RSPEC_CONTAINER_MAP_PATH
      RSPEC_MATCHING_TESTS_PATH
    ].freeze
    def initialize
      missing_env_variables = REQUIRED_ENV_VARIABLES.select { |key| ENV[key.to_s].blank? }
      raise "[predictive tests] Missing ENV variable(s): #{missing_env_variables.join(',')}." unless missing_env_variables.empty?
      @rspec_matching_tests_path = ENV['RSPEC_MATCHING_TESTS_PATH']
      @rspec_container_map_path = ENV['RSPEC_CONTAINER_MAP_PATH']
      @containers_config_path = ENV['RSPEC_CONTAINERS_CONFIG_PATH'].presence || DEFAULT_CONTAINERS_CONFIG_PATH
    end

    def glob_pattern?(pattern)
      pattern.include?('*') || pattern.include?('?') || pattern.include?('[')
    end

    # Normalize path: remove leading './' and clean
    def normalize(path)
      Pathname.new(path).cleanpath.to_s.sub(%r{^./}, '')
    end

    # Match file with both glob and exact patterns
    def matches_patterns?(file, patterns)
      patterns.any? do |pattern|
        norm_pattern = normalize(pattern)
        if glob_pattern?(norm_pattern)
          File.fnmatch?(norm_pattern, file, File::FNM_PATHNAME | File::FNM_EXTGLOB)
        else
          file == normalize(norm_pattern)
        end
      end
    end

    def execute
      container_spec_map = Hash.new { |h, k| h[k] = [] }
      config = YAML.load_file(containers_config_path)
      read_array_from_file(rspec_matching_tests_path).each do |file|
        next if file.include?('unit')

        matched_category = nil
        config.each do |category, values|
          specs = values['specs'] || []
          excludes = values['exclude'] || []

          if matches_patterns?(file, specs) && !matches_patterns?(file, excludes)
            matched_category = category
            break
          end
        end

        if matched_category
          container_spec_map[matched_category] << file
        else
          container_spec_map[:no_match] << file
        end
      end
      puts "No container match files: #{container_spec_map[:no_match]}" if container_spec_map.key?(:no_match)
      write_hash_to_file(rspec_container_map_path, container_spec_map)
    end

    private

    attr_reader :rspec_matching_tests_path, :rspec_container_map_path, :containers_config_path
  end
end
