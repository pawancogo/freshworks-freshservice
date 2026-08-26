# frozen_string_literal: true
module Task
  module Services
    module BusinessRule
      module Serializers
        class ParamsSerializer < BaseSerializer
          attr_reader :params

          def initialize(params:, options: {})
            @params = params
            @options = options
          end

          private

          def extract_field_value(field, result)
            if params.key?(field)
              value = params[field]
              # Normalize HTML for description fields (same as ticket BR)
              value = normalize_description_html(value) if (field.to_sym == :description || field.to_sym == :description_html) && value.present?
              result[field.to_s] = value
            elsif field == :custom_field_attributes
              values = params[:custom_field] || {}
              extract_custom_field(values, result)
            end
          end

          def extract_custom_field(values, result)
            values.each do |field_name, field_value|
              result[field_name] = field_value
            end
          end
        end
      end
    end
  end
end
