# frozen_string_literal: true

module Problem
  module Services
    module BusinessRule
      module Serializers
        class ParamsSerializer < BaseSerializer

          def initialize(entity:, options: nil, current_account: Account.current)
            @entity = entity
            @options = options
            @current_account = current_account
          end

          private

          def extract_field_value(field, result)
            if respond_to?(field, true) && safe_send("#{field}_present?")
              result[field.to_s] = safe_send(field)
            elsif @entity.key?(field)
              result[field.to_s] = @entity[field]
            elsif field == :custom_field_attributes
              values = @entity[:custom_fields] || {}
              extract_custom_field(values, result)
            end
          end

          def owner_id
            @entity.dig(:owner_id) || @entity.dig(:agent_id)
          end

          def owner_id_present?
            @entity.key?(:owner_id) || @entity.key?(:agent_id)
          end

          def description_html
            @entity.dig(:problem_body_attributes, :description) || @entity.dig(:description)
          end

          def description_html_present?
            @entity.key?(:problem_body_attributes) || @entity.key?(:description)
          end

          def attachment_ids
            @entity.dig(:attachment_ids) || []
          end

          def attachment_ids_present?
            @entity.key?(:attachment_ids)
          end

          def problem_cause
            @entity.dig(:problem_cause, :description)
          end

          def problem_cause_present?
            @entity.key?(:problem_cause)
          end

          def problem_symptom
            @entity.dig(:problem_symptom, :description)
          end

          def problem_symptom_present?
            @entity.key?(:problem_symptom)
          end

          def problem_impact
            @entity.dig(:problem_impact, :description)
          end

          def problem_impact_present?
            @entity.key?(:problem_impact)
          end

          def config_item_ids
            return get_ci_list if @entity.key?(:assets)
            @entity.dig(:cmdb_requests_attributes, :item_ids) || []
          end

          def config_item_ids_present?
            @entity.key?(:assets) || @entity.key?(:cmdb_requests_attributes)
          end

          def get_ci_list
            return [] unless @entity.dig(:assets)
            Account.current.config_items.where(display_id: @entity.dig(:assets)).ids
          end

          def extract_custom_field(values, result)
            values.each do |cust_field, value|
              result[cust_field] = value
            end
          end
        end
      end
    end
  end
end
