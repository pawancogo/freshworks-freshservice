# frozen_string_literal: true

module Itil
  module FormFields
    class DefaultFieldsTemplateBuilder
      include Itil::FormFields::DefaultFieldsConfig

      def initialize(overriden_fields:)
        @overriden_fields = Hash(overriden_fields)
      end

      def build
        default_fields_list.map do |field_config|
          field_name = field_config[:name]
          override_config = Hash(default_fields_config_override[field_name.to_sym])

          if dependent_field?(field_config)
            config_override = { first_level: override_config, second_level: default_fields_config_override[:sub_category], third_level: default_fields_config_override[:item_category] }
            ::FormService::Field::DependentFieldTemplateBuilder.new(overriden_field: @overriden_fields[field_name], field_config: field_config, config_override: config_override).build
          else
            ::FormService::Field::TemplateBuilder.new(overriden_field: @overriden_fields[field_name], field_config: field_config, overriden_field_config: override_config).build
          end
        end
      end

      private

      def default_fields_list
        raise NotImplementedError
      end

      def default_fields_config_override
        @default_fields_config_override ||= {}
      end

      def dependent_field?(field_config)
        field_config.key?(:dependent) && field_config[:dependent] == true
      end
    end
  end
end
