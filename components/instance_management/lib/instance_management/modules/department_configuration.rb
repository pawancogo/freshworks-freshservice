# frozen_string_literal: true

module InstanceManagement
  module Modules
    class DepartmentConfiguration < InstanceManagement::Core::Configuration
      def scoper
        Account.current.departments.includes(%i[head prime_user users department_domains flexifield_0])
      end

      def export(model)
        Itil::DepartmentBlueprint.render_as_hash(model, view: :config_export)
      end

      def import(department, api_name, model_hash, import_options = {})
        department ||= scoper.new(api_name: api_name)
        department.prime_user_id = resolve(:UserConfiguration, model_hash.delete(:prime_user), resolve_params)
        department.head_id = resolve(:UserConfiguration, model_hash.delete(:head), resolve_params)

        member_api_names = model_hash.delete(:members)
        department.skip_domain_validation = model_hash.delete(:skip_domain_validation)
        resolve_custom_fields_hash(model_hash)
        department.assign_attributes(model_hash)
        department.import = true
        department.save!
        import_members(department, member_api_names)
        self.import_status = nil if import_options[:pass].present? && import_options[:pass] >= 3
        import_result(:completed, department)
      end

      private

      def resolve_params
        selective_sync? ? {} : { save_partially_completed: true }
      end

      def resolve_custom_fields_hash(model_hash)
        department_form = Account.current.department_form_from_cache
        model_hash[:custom_field].slice!(*department_form.custom_fields.map(&:name).map(&:to_sym))
        ParamsHelper.assign_checkbox_value(model_hash[:custom_field], department_form.custom_checkbox_fields.map(&:name).map(&:to_sym)) if model_hash[:custom_field]
      end

      def import_members(department, member_api_names)
        user_ids = (member_api_names || []).map { |api_name| resolve(:UserConfiguration, api_name, {save_partially_completed: true}) }.compact

        detachable_user_ids = department.user_ids - user_ids
        department.add_members(user_ids - department.user_ids)
        detachable_user_ids.each { |user_id| department.detach_user(user_id) }
      end

      def construct_hyperlink(model)
        "/itil/departments/#{model.id}"
      end

      def fallback_url(_workspace_id)
        '/itil/departments'
      end
    end
  end
end
