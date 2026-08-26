# frozen_string_literal: true

module FormService
  module Field
    class DependentFieldTemplateBuilder
      def initialize(overriden_field:, field_config:, config_override: {})
        @overriden_field = overriden_field
        @field_config = field_config
        @config_override = Hash(config_override)
      end

      def build
        overriden_config = @config_override[:first_level]
        @field_config[:fields] = Array(build_second_level_field(field_config: @field_config[:fields].first)) if sub_levels_present?(field_config: @field_config)
        ::FormService::Field::TemplateBuilder.new(overriden_field: @overriden_field, field_config: @field_config, overriden_field_config: overriden_config).build
      end

      private

      def build_second_level_field(field_config: {})
        overriden_config = @config_override[:second_level]
        field_config[:fields] = Array(build_third_level_field(field_config: field_config[:fields].first)) if sub_levels_present?(field_config: field_config)
        ::FormService::Field::TemplateBuilder.new(overriden_field: @overriden_field.try(:second_level_field), field_config: field_config, overriden_field_config: overriden_config).build
      end

      def build_third_level_field(field_config: {})
        overriden_config = @config_override[:third_level]
        ::FormService::Field::TemplateBuilder.new(overriden_field: @overriden_field.try(:third_level_field), field_config: field_config, overriden_field_config: overriden_config).build
      end

      def sub_levels_present?(field_config:)
        field_config[:fields] && field_config[:fields].first.present?
      end
    end
  end
end
