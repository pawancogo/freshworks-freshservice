# frozen_string_literal: true

# ==========================================================================
# Purge Records Configuration Processor
# ==========================================================================
#
# This script is used by CI to:
# 1. Validate config/purge_records.yml
# 2. Auto-add new sidekiq queues to config/sidekiq_classification.yml
# 3. Generate model-specific Kairos rake tasks for new models
# 4. Generate migration files that invoke the rake tasks
#
# Usage:
#   ruby scripts/purge_records_processor.rb
#
# Exit codes:
#   0 - Success (changes may or may not have been made)
#   1 - Validation error
# ==========================================================================

require 'yaml'
require 'set'
require 'fileutils'

require_relative 'purge_records_processor/model_validator'
require_relative 'purge_records_processor/sidekiq_updater'
require_relative 'purge_records_processor/kairos_generator'

module Scripts
  class PurgeRecordsProcessor
    include ModelValidator
    include SidekiqUpdater
    include KairosGenerator

    PURGE_CONFIG_PATH = 'config/purge_records.yml'

    def initialize
      @errors = []
      @warnings = []
      @changes_made = false
      @new_models = []
      @latest_migration_timestamp = nil
    end

    def process
      print_header
      config = load_and_validate_config
      process_enabled_models(config) if config
      print_results
    end

    private

    def print_header
      puts '=' * 70
      puts 'Purge Records Configuration Processor'
      puts '=' * 70
      puts
    end

    def print_results
      puts '=' * 70
      return print_errors if @errors.any?

      print_warnings
      print_success_message
      puts '=' * 70
      true
    end

    def print_errors
      puts "❌ FAILED with #{@errors.size} error(s):"
      @errors.each { |e| puts "  - #{e}" }
      false
    end

    def print_warnings
      return unless @warnings.any?

      puts '⚠️  Warnings:'
      @warnings.each { |w| puts "  - #{w}" }
    end

    def print_success_message
      if @changes_made
        puts '✓ Processing complete. Changes were made.'
        print_new_models_info if @new_models.any?
      else
        puts '✓ Processing complete. No changes needed.'
      end
    end

    def print_new_models_info
      puts
      puts "Generated files for new models: #{@new_models.join(', ')}"
      puts '  - Added rake tasks to lib/tasks/kairos_scheduler.rake'
      puts '  - Created migration files in db/migrate/'
      puts
      puts 'On deployment, migrations will auto-register with Kairos.'
    end

    def load_and_validate_config
      return config_not_found unless File.exist?(PURGE_CONFIG_PATH)

      config = parse_yaml_config
      return nil unless config
      return nil unless validate_config_structure(config)

      config['models'].each { |model_key, model_config| validate_model(model_key, model_config, config['models']) }

      return nil if @errors.any?

      config
    end

    def config_not_found
      @errors << "Config file not found: #{PURGE_CONFIG_PATH}"
      nil
    end

    def parse_yaml_config
      YAML.safe_load_file(PURGE_CONFIG_PATH, aliases: true)
    rescue Psych::SyntaxError => e
      @errors << "YAML syntax error: #{e.message}"
      nil
    end

    def validate_config_structure(config)
      unless config.is_a?(Hash)
        @errors << 'Config must be a YAML hash'
        return false
      end

      unless config['models'].is_a?(Hash)
        @errors << "Config must have a 'models' section"
        return false
      end

      true
    end

    def process_enabled_models(config)
      models = config['models'] || {}
      enabled_models = models.select { |_, c| c['enabled'] != false }

      puts "  ✓ Found #{models.size} models (#{enabled_models.size} enabled)"
      puts

      puts 'Step 2: Checking sidekiq_classification.yml...'
      update_sidekiq_classification(enabled_models)
      puts

      puts 'Step 3: Checking for new models requiring Kairos registration...'
      generate_kairos_rake_tasks_and_migrations(enabled_models)
      puts
    end
  end
end

if __FILE__ == $PROGRAM_NAME
  processor = Scripts::PurgeRecordsProcessor.new
  success = processor.process
  exit(success ? 0 : 1)
end
