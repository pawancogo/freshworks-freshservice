# frozen_string_literal: true

require 'tzinfo/data'
require 'fugit'

module Scripts
  class PurgeRecordsProcessor
    module ModelValidator
      REQUIRED_FIELDS = %w[scope_method sidekiq_queue cron].freeze
      OPTIONAL_FIELDS = %w[
        enabled description retention_months retention_days batch_size
        delay_between_batches purge_scope purge_condition associations
        requires_acts_as_tenant worker_class filter_accounts_by_timezone
        retention_column
      ].freeze
      SIDEKIQ_CONFIG_PATH = 'config/sidekiq_classification.yml'

      def validate_model(model_key, model_config, all_models = {})
        prefix = "Model '#{model_key}'"
        errors_before = @errors.size

        unless model_config.is_a?(Hash)
          @errors << "#{prefix}: configuration must be a hash"
          puts "  ✗ #{model_key}: invalid - configuration must be a hash"
          return
        end

        validate_required_fields(prefix, model_config)
        validate_cron_format(prefix, model_config['cron'])
        validate_sidekiq_queue_allowed(prefix, model_config, all_models, model_key)
        validate_optional_fields(prefix, model_config)
        warn_unknown_fields(prefix, model_config)
        report_validation_result(model_key, errors_before)
      end

      private

      def validate_required_fields(prefix, model_config)
        REQUIRED_FIELDS.each do |field|
          value = model_config[field]
          @errors << "#{prefix}: missing required field '#{field}'" if value.nil? || value.to_s.strip.empty?
        end
      end

      def validate_cron_format(prefix, cron)
        return unless cron
        return if Fugit::Cron.parse(cron)

        @errors << "#{prefix}: invalid cron expression '#{cron}'"
      end

      def validate_sidekiq_queue_allowed(prefix, model_config, all_models, current_model_key)
        queue = model_config['sidekiq_queue']
        return unless queue && File.exist?(SIDEKIQ_CONFIG_PATH)

        classification = load_sidekiq_classification
        server_queues = classification.keys

        if server_queues.include?(queue)
          @errors << "#{prefix}: sidekiq_queue '#{queue}' is already a server queue; use a unique queue name"
          return
        end

        other_models_queues = all_models.except(current_model_key).values.filter_map { |c| c['sidekiq_queue'] }
        return unless other_models_queues.include?(queue)

        @errors << "#{prefix}: sidekiq_queue '#{queue}' must be unique across purge models"
      end

      def load_sidekiq_classification
        sidekiq_config = YAML.load_file(SIDEKIQ_CONFIG_PATH)
        sidekiq_config['classification'] || {}
      end

      def validate_optional_fields(prefix, model_config)
        warn_dual_retention(prefix, model_config)
        validate_associations_type(prefix, model_config)
      end

      def warn_dual_retention(prefix, model_config)
        return unless model_config['retention_months'] && model_config['retention_days']

        @warnings << "#{prefix}: both retention_months and retention_days specified; retention_days takes precedence"
      end

      def validate_associations_type(prefix, model_config)
        return unless model_config['associations']
        return if model_config['associations'].is_a?(Array)

        @errors << "#{prefix}: associations must be an array"
      end

      def warn_unknown_fields(prefix, model_config)
        known_fields = REQUIRED_FIELDS + OPTIONAL_FIELDS
        model_config.each_key do |field|
          next if known_fields.include?(field) || field == '<<'

          @warnings << "#{prefix}: unknown field '#{field}'"
        end
      end

      def report_validation_result(model_key, errors_before)
        new_errors = @errors.size - errors_before
        if new_errors.positive?
          puts "  ✗ #{model_key}: #{new_errors} error(s)"
        else
          puts "  ✓ #{model_key}: valid"
        end
      end
    end
  end
end
