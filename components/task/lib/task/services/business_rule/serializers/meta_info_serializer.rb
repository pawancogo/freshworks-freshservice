# frozen_string_literal: true

module Task
  module Services
    module BusinessRule
      module Serializers
        class MetaInfoSerializer
          attr_reader :account, :entity, :options

          def initialize(entity:, options: {}, account: ::Account.current)
            @entity = entity
            @options = options
            @account = account
          end

          def meta_info
            {
              module_type => build_task_info,
            }
          end

          private

          def build_task_info
            info = {}
            task_fields.each { |field| add_field_info(field, info) }
            info
          end

          def add_field_info(field, info)
            if field.default?
              build_default_field_info(field, info)
            else
              build_custom_field_info(field, info)
            end
          end

          def build_default_field_info(field, info)
            value = entity[field.name]
            info[field.name] = build_info_hash(field, value, value, true, default_choice_val(field))
          end

          def build_custom_field_info(field, info)
            value = entity[field.name]

            case field.field_type
            when :custom_checkbox
              info[field.name] = build_info_hash(field, value, value, false, false)
            else
              info[field.name] = build_info_hash(field, value, value, false, nil)
            end
          end

          def build_info_hash(field, action_value, condition_value, is_default, default_val)
            {
              label: field.label,
              display_name: field.label,
              field_type: field.field_type,
              default_field: is_default,
              action_value: action_value,
              condition_value: condition_value,
              default_value: default_val
            }
          end

          def default_choice_val(field)
            if field.name.to_sym == :status
              RequestStore.delete(:task_business_rule_dependency_status) || integrize(field.choices_hash.first&.first)
            elsif field.name.to_sym == :notify_before
              integrize(field.choices_hash.first&.first)
            end
          end

          def task_fields
            return [] if taskable_type.blank?

            account.task_fields_from_cache(taskable_type.to_sym)
          rescue StandardError
            []
          end

          def module_type
            options[:module_type].to_sym
          end

          def taskable_type
            @taskable_type ||= options[:parent_model]
          end

          def integrize(val)
            Integer(val) rescue val
          end
        end
      end
    end
  end
end
