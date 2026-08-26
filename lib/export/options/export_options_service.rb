# frozen_string_literal: true

module Export
  module Options
    class ExportOptionsService
      include Export::Options::ExportOptionsServiceRegistryConcern

      attr_accessor :options

      def self.audit_enabled?
        false
      end

      def initialize(options = {})
        options = {} if options.nil?
        @options = options.symbolize_keys
      end

      def push_to_central_v2?
        false
      end

      def validate_options
        errors = {}
        return errors unless should_validate_keys?

        required_keys = default_required_keys + additional_keys - excluded_keys
        actual_keys = options.keys
        missing_keys = required_keys - actual_keys
        if missing_keys.any?
          Rails.logger.error "MISSING_KEYS_IN_DATA_EXPORT_MODEL: #{missing_keys}"
          errors[:missing_keys] = missing_keys
        end

        errors
      end

      def collect_central_options_changes
        # Combine required and additional keys, then remove the excluded keys
        actual_keys = (default_required_keys + additional_keys) - excluded_keys

        # Collect the values from options for the final keys
        actual_keys.each_with_object({}) do |key, changes|
          changes[key] = options[key] if options[key].present?
        end
      end

      def should_validate_keys?
        options.present?
      end

      def should_collect_central_options_changes?
        options.present?
      end

      def default_required_keys
        # These are default that are required for any export options. individual export options can override this method
        # if needed
        [:columns, :filters, :format]
      end

      def additional_keys
        []
      end

      def excluded_keys
        []
      end
    end
  end
end
