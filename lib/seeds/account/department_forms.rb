# frozen_string_literal: true
module Seeds
  module Account
    class DepartmentForms < Seeds::BaseFixture
      def seed
        field_params = [
          { label: 'Department Name'.freeze, type: DepartmentFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text], default: true, name: "name".freeze, required: true },
          { label: 'Description'.freeze, type: DepartmentFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_paragraph], default: true, name: "description".freeze },
          { label: 'Domains for this Department'.freeze, type: DepartmentFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text], default: true, name: "domain_names".freeze },
          { label: 'Department Head'.freeze, type: DepartmentFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text], default: true, name: "head_name".freeze },
          { label: 'Prime User'.freeze, type: DepartmentFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text], default: true, name: "prime_user_name".freeze }
        ]
        field_params.each do |field_param|
          field_param[:id] = SecureRandom.hex(18)
        end
        department_form = current_account.department_forms.find_or_initialize_by(name: 'Default Department Form'.freeze)

        return unless department_form.new_record?
        begin
          department_form.fields = current_account.cloned_account? ? [] : field_params
          department_form.save_with_fallback
        rescue => e
          NewRelic::Agent.notice_error(e, errors: department_form.errors.messages.to_s)
        end
      end
    end
  end
end
