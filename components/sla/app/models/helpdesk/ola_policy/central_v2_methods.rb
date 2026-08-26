# frozen_string_literal: true

class Helpdesk::OlaPolicy
  module CentralV2Methods
    extend ActiveSupport::Concern

    included do
      include ::Helpdesk::BaseLevelPolicy::CentralMethods
    end

    def handle_value_transformation(all_conditions)
      all_conditions.each do |key, conditions|
        conditions.each do |condition|
          case key
          when /#{Itil::ChangeField::MSCF_COL_PREFIX}/, /#{Itil::ChangeField::LF_VIR_COL_PREFIX}/, /#{Import::CustomField::MSF_VIR_COL_PREFIX[:ticket]}/
            condition[:value] = handle_dropdown_field_transformation(key, condition[:value], condition.dig(:evaluate_on))
          else
            condition.dig(:evaluate_on)&.include?('task_form') ? handle_task_value_transformation(key, condition) : handle_parent_entity_value_transformation(key, [condition])
          end
        end
      end
      handle_custom_field_label_transformation(all_conditions)
    end

    def handle_task_dropdown_field(fld, values)
      values.is_a?(Array) ? values.map { |val| fld.choices_id_to_value[val.to_i] } : fld.choices_id_to_value[values.to_i]
    end

    def handle_custom_field_label_transformation(conditions)
      conditions.deep_dup.each do |key, condition|
        next unless condition.first.dig(:evaluate_on)
        custom_field_label = parent_entity_field_label(key, condition.first.dig(:evaluate_on))
        conditions[custom_field_label] = conditions.delete(key)
      end
    end

    def handle_task_value_transformation(key, condition)
      field = module_specific_task_field(key, condition.dig(:evaluate_on))
      handle_parent_entity_value_transformation(key, [condition]) && return unless field.custom_field? && field.dropdown?
      condition[:value] = condition[:value].each_with_object([]) { |val, res_array| res_array << handle_task_dropdown_field(field, val) }
    end

    def parent_entity_field_label(key, evaluate_on)
      return task_field_label(key, evaluate_on) if evaluate_on.include?('task_form')
      field = fetch_field_by_column_name(key, evaluate_on)
      return field[:label] if field.present? && !field.is_default_field?
      nested_fields = evaluate_on.to_sym.eql?(:ticket) ? Account.current.nested_fields_from_cache.map(&:nested_ticket_fields) : Account.current.safe_send("#{evaluate_on}_nested_fields_from_cache").map(&:nested_fields)
      nested_field = nested_fields.flatten.detect { |x| x.name == key.to_s }
      return nested_field[:label] if nested_field.present?
      key
    end

    def task_field_label(key, evaluate_on)
      field = module_specific_task_field(key, evaluate_on)
      (field.present? && !field.default?) ? field.label : key
    end

    def module_specific_task_field(key, evaluate_on)
      fields = instance_variable_get("@#{evaluate_on}_fields") || instance_variable_set("@#{evaluate_on}_fields", Account.current.safe_send("#{evaluate_on}").fields)
      fields.detect { |x| x.safe_send(:name) == key.to_s }
    end
  end
end
