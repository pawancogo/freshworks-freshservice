# frozen_string_literal: true
module Itil
  module ApiPlanningFieldsHelper
    def update_param(desc_value = '<div>Test content</div>')
      { description: desc_value }
    end

    def update_params(desc_value = '<div>Test content</div>', attachment_value = [1])
      { description: desc_value, attachments: attachment_value }
    end

    def update_attachment_param(attachment_value = [1])
      { attachments: attachment_value }
    end

    def invalid_additional_update_params(desc_value = '<div>Test content</div>', attachment_value = [1])
      { description: desc_value, attachments: attachment_value, test: 'test' }
    end

    def cntr_params(id = 'problem_cause', obj = problem, type = 'itil_problems')
      { id: id, type: type, "#{itil_module_display_id(type)}": obj.display_id }
    end

    def invalid_cntr_params(obj, type = 'itil_problems')
      { id: 'problem_cause_invalid', type: type, "#{itil_module_display_id(type)}": obj.display_id }
    end

    def index_cntr_params(obj, type = 'itil_problems')
      { type: type, "#{itil_module_display_id(type)}": obj.display_id }
    end

    def itil_feature_error
      'The Itil Modules feature(s) is/are not supported in your plan. Please upgrade your account to use it.'
    end

    def error_message(field_name = 'id', message = 'Invalid value', code = 'invalid_value')
      { 'description' => 'Validation failed', 'errors' => [{'field' => field_name, 'message' => message, 'code' => code }]}
    end

    def attachment_error_message(field_name = 'attachments', message = 'It should be of type Positive Integer', code = 'invalid_value')
      { 'description' => 'Validation failed', 'errors' => [{'field' => field_name, 'message' => message, 'code' => code, 'nested_field' => 'attachments.[0]' }]}
    end

    def build_planning_field(obj, type = nil, custom_planning_field = nil)
      field = custom_planning_field ? obj.build_planning_details(custom_planning_field.id) : obj.safe_send("build_#{type}")
      field.user_id = @agent.id
      field.update(update_param)
    end

    def custom_planning_field(planning_field_name = "cf_#{Time.now.to_i}")
      custom_planning_field = @account.change_planning_fields.build(label: Faker::Lorem.characters(number: 10), field_type: 'planning_field', field_options: ({ 'meta' => ({ visible_in_portal: true, editable_in_portal: true, required_in_portal: false }) }), description: '', active: true, position: 22, choices: ([]))
      custom_planning_field.name = planning_field_name
      custom_planning_field.save
      @account.clear_change_planning_fields_from_cache
      custom_planning_field
    end

    def itil_module_display_id(type)
      module_name = Itil::ApiChildObjectConstants::PARENT_MAPPING[type].to_s.singularize
      type.eql?('itil_changes') ? module_name.gsub('itil_', '').concat('_id').to_sym : module_name.concat('_id').to_sym
    end
  end
end
