# frozen_string_literal: true
module ItilBusinessRule
  module Services
    module ExecutorConfigs
      module CustomFieldHandler
        class Base
          attr_reader :module_id, :module_type, :cf_name_prefix

          def initialize(params:, condition_evaluator: ItilBusinessRule::Services::ExecutorConfigs::ConditionEvaluator)
            @module_id = params[:module_id]
            @module_type = params[:module_type]
            @cf_name_prefix = params[:cf_name_prefix]
            @condition_evaluator = condition_evaluator
          end

          def handle_custom_fields(br_rules)
            user_details = Users::Services::PublicInterface.new.user_details_for_business_rules
            br_rules.each do |br_rule|
              additional_rule_handling(br_rule)
              action_data = br_rule.dig('action_data', 'action')
              br_rule['action_data']['action'] = transform_custom_field_name(action_data) if action_data.present?
              condition_data = br_rule.dig('condition_data')&.then { |cd| cd['all'] || cd['any'] }
              cond_type = br_rule.dig('condition_data', 'all').present? ? 'all' : 'any'
              @condition_evaluator.new(user_details: user_details, condition_data: condition_data).handle_restricted_user_fields
              br_rule['condition_data'][cond_type] = transform_custom_field_name(condition_data) if condition_data.present?
            end
          end

          def filter_br_actions?
            raise StandardError, 'Subclasses must implement filter_br_actions?'
          end

          private

          def transform_custom_field_name(data_array)
            data_array.each do |data_hash|
              custom_fields_before_transform_hook
              data_hash['name'] = rename_field_name(data_hash['name'])
              data_hash['value'] = transform_date_value(data_hash) if data_hash['operator'].eql?('is_in_the_range')
              data_hash['value'] = transform_placeholder_value(data_hash) if data_hash['placeholder'] && handle_placeholder_value?(data_hash)
              data_hash['nested_levels'] = rename_field_name(data_hash['nested_levels']) if data_hash['nested_levels'].present?
            end
          end

          def rename_field_name(fld_name)
            if fld_name.is_a?(Array)
              fld_name = fld_name.map { |field_name| add_prefix_and_remove_acc_id(field_name) }
            else
              fld_name = add_prefix_and_remove_acc_id(fld_name)
            end
            fld_name
          end

          def transform_date_value(data_hash)
            return data_hash['value'] if data_hash['value'].is_a?(Array)
            data_hash['value'].split(' - ')
          end

          def add_prefix_and_remove_acc_id(field_name)
            is_custom_field = custom_field?(field_name)

            field_name = field_name.delete_suffix("_#{Account.current.id}")
            is_custom_field ? "#{cf_name_prefix}#{field_name}" : field_name
          end

          def custom_field?(field_name)
            field_name.start_with?('cf_') || field_name.end_with?("_#{Account.current.id}")
          end

          def handle_placeholder_value?(data_hash)
            true
          end

          def transform_placeholder_value(data_hash)
            data_hash['value']
          end

          def additional_rule_handling(br_rule); end

          def custom_fields_before_transform_hook; end
        end
      end
    end
  end
end
