# frozen_string_literal: true

module FormService
  module Field
    class TemplateBuilder
      def initialize(overriden_field:, field_config:, overriden_field_config: {})
        @overriden_field = overriden_field
        @field_config = field_config
        @overriden_field_config = Hash(overriden_field_config)
      end

      def build
        new_config = @field_config.merge(@overriden_field_config)
        ::FormService::Field::Template::ATTRIBUTES.each do |attribute|
          field_val = new_config[attribute]
          new_config[attribute] = @overriden_field.send(attribute) if field_val.nil? && @overriden_field && @overriden_field.respond_to?(attribute)
        end
        ::FormService::Field::Template.new(**new_config)
      end
    end
  end
end
