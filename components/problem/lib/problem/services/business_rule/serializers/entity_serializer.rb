# frozen_string_literal: true

module Problem
  module Services
    module BusinessRule
      module Serializers
        class EntitySerializer < BaseSerializer
          attr_reader :entity

          def initialize(entity:, options: nil)
            @entity = entity
            @options = options || {}
            @all_problem_fields = entity.workspace.all_problem_fields_from_cache || []
          end

          private

          def problem_impact
            entity.try(:problem_impact_desc)
          end

          def problem_cause
            entity.try(:problem_cause_desc)
          end

          def problem_symptom
            entity.try(:problem_symptom_desc)
          end

          def workaround
            entity.workaround.try(:id)
          end

          def solution
            entity.solution.try(:id)
          end

          def planned_start_date
            entity.try(:planned_start_date_time)
          end

          def planned_end_date
            entity.try(:planned_end_date_time)
          end

          def attachments
            entity.attachment_ids
          end

          def custom_field_attributes
            get_custom_fields_as_hash
          end

          def extract_field_value(field, result)
            if field == :custom_field_attributes
              values = custom_field_attributes
              if values.is_a?(Hash)
                values.each do |custom_field_key, custom_field_value|
                  result[custom_field_key.to_s] = custom_field_value
                end
              end
              populate_nested_field_values(values, result)
            else
              super(field, result)
            end
          end

          def get_custom_fields_as_hash
            values = (entity.present? && entity.custom_field) ? entity.custom_field_values : {}
            # ignorable_cust_fields = @all_problem_fields.filter_map { |field| field.name if !field.is_default_field? && !field.global_field? } if Itil::ApiProblemConstants::MOVE_WS_ACTIONS.include?(@options[:current_action])
            # values.extract!(*ignorable_cust_fields) if ignorable_cust_fields.present?
            values || {}
          end

          def populate_nested_field_values(custom_field_values, result)
            return result unless entity.respond_to?(:workspace)

            @all_problem_fields.each do |field|
              next unless field.field_type == 'nested_field'
              # Get the main field value
              field_value = custom_field_values[field.name]
              result[field.name.to_s] ||= field_value
            end
            result
          end
        end
      end
    end
  end
end
