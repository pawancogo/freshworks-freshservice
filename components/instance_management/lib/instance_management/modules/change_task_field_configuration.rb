# frozen_string_literal: true

module InstanceManagement
  module Modules
    class ChangeTaskFieldConfiguration < ServiceFormFieldConfiguration

      def scoper
        Task::TaskFormHelper.active_task_form_fields(Account.current, :change)
      end

      def service_form
        Task::TaskFormHelper.change_task_form(Account.current)
      end

      def post_import(service_form, _field)
        service_form.send(:clear_form_cache)
      end

      private

      def construct_hyperlink(model)
        "/ws/#{model.workspace_id}/admin/form_fields/change#task_fields"
      end

      def fallback_url(workspace_id)
        "/ws/#{workspace_id}/admin/form_fields/change#task_fields"
      end
    end
  end
end
