# frozen_string_literal: true

module Export
  module Options
    class ExportOptionsBuilder
      EXPORT_PARAMS_EXPECTED_KEYS = %i[
            client_ip
      ].freeze

      ExportParamsStruct = Struct.new(
        *EXPORT_PARAMS_EXPECTED_KEYS,
        keyword_init: true
      )

      attr_reader :export_params

      def initialize(export_params)
        @export_params = ExportParamsStruct.new(export_params.slice(*EXPORT_PARAMS_EXPECTED_KEYS))
      end

      def build_export_options
        options = build_base_options
        options.merge!(build_additional_options)
        exclude_keys_from_options(options)
        options[:client_ip] = export_params.client_ip
        options
      end

      def build_base_options
        {
          columns: build_columns,
          filters: build_filters,
          format: get_format
        }
      end

      def build_columns
        []
      end

      def build_filters
        []
      end

      def get_format
        'csv'
      end

      def build_additional_options
        {}
      end

      def excluded_keys
        []
      end

      def exclude_keys_from_options(options)
        excluded_keys.each { |key| options.delete(key) }
        options
      end

      def excluded?(key)
        excluded_keys.include?(key)
      end
    end
  end
end
