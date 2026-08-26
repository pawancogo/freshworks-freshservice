# frozen_string_literal: true

module InstanceManagement
  module Modules
    class DepartmentFieldConfiguration < ServiceFormFieldConfiguration
      private

      def service_form
        Account.current.department_form_from_cache
      end

      def post_import(department_form, _department_field)
        department_form.clear_cache
      end

      def choice_stored_as_id
        false
      end

      def construct_hyperlink(model)
        "/admin/department_fields"
      end
      alias_method :fallback_url, :construct_hyperlink
    end
  end
end
