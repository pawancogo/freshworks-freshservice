# frozen_string_literal: true
module ItilBusinessRule
  module Services
    module InstanceManagement
      module TaskBusinessRuleHelper
        def module_name(_type = nil)
          raise NotImplementedError, 'Subclasses must implement module_name'
        end

        def field_configuration_type(field_type = nil)
          # module_name will be ticket_task, problem_tsck, change_task
          field_type ||= module_name
          if field_type.to_sym == :current_user
            :UserFieldConfiguration
          else
            "#{module_name.to_s.camelize}FieldConfiguration".to_sym
          end
        end

        def picklists_configuration_type(nested_choice_type)
          'Itil::ItTaskFormFieldChoiceConfiguration'.to_sym
        end

        def fields_based_on_type(field_type = nil)
          field_type ||= module_name
          case field_type.to_sym
          when :current_user
            user_interface.contact_fields_from_cache
          else
            ::Task::TaskFormHelper.active_task_form_fields(::Account.current, Task::Status::PARENT_FORM_CLASS[module_name.to_sym])
          end
        end

        def transform_status_value(field_value)
          task_fields = fields_based_on_type(module_name)
          status_field = task_fields.detect { |field| field.name.eql?('status') }
          return field_value unless status_field

          status_choice = status_field.choices.detect { |choice| choice.id.to_s.eql?(field_value.to_s) }
          return field_value unless status_choice

          add_sandbox_marker(status_choice, 'Itil::ItTaskFormFieldChoiceConfiguration'.to_sym, field: status_field)
        end

        def add_filter_conditions_to_marker(marker_obj, field)
          return unless marker_obj && field
          marker_obj[:filter_conditions] = {
            module: Task::Status::PARENT_FORM_CLASS[module_name.to_sym],
            field_id: field.id,
            field_api_name: field.api_name
          }
        end

        def marker_entity_id(model_obj, field)
          return model_obj.id unless field && model_obj.class.name == 'Itil::ItTaskFormFieldChoice'
          "#{field.id}$$#{model_obj.id}"
        end

        def resolve_status_value(field_value)
          task_fields = fields_based_on_type(module_name)
          status_field = task_fields.detect { |field| field.name.eql?('status') }
          return field_value unless status_field

          choice_id = parse_choice_id_from_value(field_value)

          status_choice = status_field.choices.detect { |choice| choice.id.eql?(choice_id.to_s) }
          status_choice&.id || field_value
        end

        def resolve_action_names(action_data)
          action_data
        end

        def choice_column(_field, _type)
          :id
        end

        def field_picklists(field)
          field.choices
        end

        def should_transform_field?(field)
          field.custom && %w[custom_dropdown].include?(field.field_type.to_s)
        end

        def field_api_name(field_name, field_type)
          fields = fields_based_on_type(field_type)
          field = fields.detect { |field| field.name.eql?(field_name) }
          return field_name if field.blank? || field.try(:default_field?)

          add_sandbox_marker(field, field_configuration_type(field_type), field: field)
        end

        def resolve_picklist_value_by_id(picklists, field_value)
          choice_id = parse_choice_id_from_value(field_value)
          picklists.detect { |choice| choice.id.to_s == choice_id.to_s }&.id || field_value
        end

        def transform_field_name?(_field_name)
          true
        end

        private

        def parse_choice_id_from_value(value)
          return value if value.blank?

          value.to_s.include?('$$') ? value.to_s.split('$$').last : value
        end

        def user_interface
          @user_interface ||= Users::Services::PublicInterface.new
        end
      end
    end
  end
end
