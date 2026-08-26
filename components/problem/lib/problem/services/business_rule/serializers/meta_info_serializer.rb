# frozen_string_literal: true

module Problem
  module Services
    module BusinessRule
      module Serializers
        class MetaInfoSerializer
          ACTION_BASED_BR_FIELDS = %w[add_task edit_task delete_task].freeze
          def initialize(entity:, options: nil)
            @entity = entity
            @options = options
          end

          def meta_info
            @info = {}
            @info[:problem] = {}
            @info[:user] = {}
            populate_analysis_solution_fields(@info[:problem])
            populate_problem_fields(@info[:problem])
            populate_due_by_field(@info[:problem])
            populate_attachment_field(@info[:problem])
            populate_config_item_field(@info[:problem])
            populate_action_based_br_fields(@info[:problem]) if Account.current.itsm_task_business_rule?
            populate_move_entity_ws_field(@info[:problem])
            @info
          end

          private

          def populate_analysis_solution_fields(info)
            ::Problem::Services::ConditionFilters::FieldsData::Constants.problem_analysis_solution_fields.each do |field|
              field_name = field[:name]
              info_hash(field_name, field,  @entity[field_name],  @entity[field_name], true, nil, info)
            end
          end

          def populate_problem_fields(info)
            Account.current.all_problem_fields_from_cache.each do |field|
              field_name = field.name
              if field.field_type == 'nested_child'
                info[field_name] = {}
                info[field_name][:label] = field.label
              end
              get_field_values(field, field_name, info)
            end
          end

          def get_field_values(field, field_name, info)
            return if field.field_type.eql?('nested_child')
            if respond_to?(field_name, true)
              safe_send(field_name, field, field_name, info)
            elsif custom_field?(field)
              custom_field_data(field, field_name, info)
            elsif field.field_type.eql?('default_category')
              populate_nested_field(field, field_name, field.api_nested_choice_display_id, 1, info)
            else
              info_hash(field_name, field, @entity[field_name], @entity[field_name], field.is_default_field?, default_value(field), info)
            end
          end

          def custom_field?(field)
            !field.is_default_field?
          end

          def custom_field_data(field, field_name, info)
            if field.field_type.eql?('custom_checkbox')
              info_hash(field_name, field, @entity[field_name], @entity[field_name], false, 0, info)
            elsif field.field_type.eql?('nested_field')
              populate_nested_field(field, field_name, field.api_nested_choice_display_id, 1, info)
            elsif field.field_type.eql?('custom_dropdown')
              populate_custom_dropdown(field, field_name, info)
            else
              info_hash(field_name, field, @entity[field_name], @entity[field_name], false, nil, info)
            end
          end

          def default_value(field)
            return nil if field.field_type.eql?('nested_child')
            field.choices_hash.first.nil? ? nil : field.choices_hash.first[0]
          end

          def requester(field, field_name, info)
            actual_field_name = 'requester_id'
            info_hash(actual_field_name, field, @entity[actual_field_name], @entity[actual_field_name], field.is_default_field?, nil, info)
          end

          def agent(field, field_name, info)
            actual_field_name = 'owner_id'
            info_hash(actual_field_name, field, @entity[actual_field_name], @entity[actual_field_name], field.is_default_field?, nil, info)
          end

          def description(field, field_name, info)
            actual_field_name = 'description_html'
            info_hash(actual_field_name, field, @entity[actual_field_name], @entity[actual_field_name], field.is_default_field?, nil, info)
          end

          def group(field, field_name, info)
            actual_field_name = 'group_id'
            info_hash(actual_field_name, field, @entity[actual_field_name], @entity[actual_field_name], field.is_default_field?, nil, info)
          end

          def department(field, field_name, info)
            actual_field_name = 'department_id'
            info_hash(actual_field_name, field, @entity[actual_field_name], @entity[actual_field_name], field.is_default_field?, nil, info)
          end

          def email(field, field_name, info)
            info_hash(field_name, field, @entity[field_name], @entity[field_name], field.is_default_field?, User.current.email, info)
          end

          def populate_due_by_field(info)
            field_hash = { label: 'Due By', field_type: 'default_due_by' }
            info_hash('due_by', field_hash, @entity['due_by'], @entity['due_by'], true, nil, info)
          end

          def populate_attachment_field(info)
            field_hash = { field_type: 'default_attachments' }
            attachments = @entity['attachments'] || []
            info_hash('attachment_ids', field_hash, attachments, attachments, true, [], info)
          end

          def populate_config_item_field(info)
            field_hash = { field_type: 'default_config_items' }
            config_item_ids = @entity['config_item_ids'] || []
            info_hash('config_item_ids', field_hash, config_item_ids, config_item_ids, true, [], info)
          end

          def populate_action_based_br_fields(info)
            ACTION_BASED_BR_FIELDS.each do |field_name|
              info_hash(field_name, { label: I18n.t("js_translations.business_rules.error_messages.#{field_name}_disabled") }, nil, nil, true, nil, info)
              info[field_name][:disabled_br_action] = true
            end
          end

          def populate_move_entity_ws_field(info)
            field_name = ::BusinessRules::Constants::MOVE_ENTITY_WS_FIELD
            field_hash = { label: I18n.t("js_translations.business_rules.fields.problem.#{field_name}"), field_type: 'move_entity_ws' }
            info_hash(field_name, field_hash, nil, nil, true, '', info)
          end

          def populate_nested_field(field, field_name, nested_fields_values, level, info)
            nested_field = nested_fields_values.find { |f| f[:value] == @entity[field_name] }
            info_hash(field_name, field, nested_field&.dig(:id), @entity[field_name], field.is_default_field?, nil, info)
            populate_nested_field(field, get_next_child_field_name(field, level + 1), nested_field[:nested_options], level + 1, info) if nested_field&.dig(:nested_options).present?
          end

          def get_next_child_field_name(field, level)
            field.nested_levels.find { |f| f[:level] == level }&.dig(:name)
          end

          def populate_custom_dropdown(field, field_name, info)
            action_value = field.api_nested_choice_display_id.find { |f| f[:value] == @entity[field_name] }&.dig(:id)
            info_hash(field_name, field, action_value, @entity[field_name], false, nil, info)
          end

          def info_hash(field_name, field, action_value, condition_value, is_default_field, default_value, info)
            field_label = field[:label] || I18n.t("js_translations.business_rules.fields.#{field_name}")
            info[field_name] = {
              label: field_label,
              display_name: field.try(:field_display_name) || field_name,
              field_type: field[:field_type],
              default_field: is_default_field,
              action_value: action_value,
              condition_value: condition_value,
              default_value: default_value
            }
          end
        end
      end
    end
  end
end
