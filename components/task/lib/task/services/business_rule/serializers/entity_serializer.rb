# frozen_string_literal: true

module Task
  module Services
    module BusinessRule
      module Serializers
        class EntitySerializer < BaseSerializer
          attr_reader :entity

          def initialize(entity:, options: nil)
            @entity = entity
            @options = options || {}
          end

          private

          def custom_field_attributes
            entity.custom_field || {}
          end

          def extract_field_value(field, result)
            if field == :custom_field_attributes
              values = custom_field_attributes
              if values.is_a?(Hash)
                values.each do |field_name, field_value|
                  result[field_name] = field_value
                end
              end
            else
              super(field, result)
              # Normalize HTML for description fields (same as ticket BR)
              result[field.to_s] = normalize_description_html(result[field.to_s]) if (field.to_sym == :description || field.to_sym == :description_html) && result[field.to_s].present?
            end
          end
        end
      end
    end
  end
end
