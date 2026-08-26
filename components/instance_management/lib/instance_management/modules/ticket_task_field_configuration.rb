# frozen_string_literal: true

module InstanceManagement
  module Modules
    class TicketTaskFieldConfiguration < ServiceFormFieldConfiguration
      def scoper
        Task::TaskFormHelper.active_task_form_fields(Account.current, :ticket)
      end

      def service_form
        Task::TaskFormHelper.ticket_task_form(Account.current)
      end

      def post_import(service_form, _field)
        service_form.send(:clear_form_cache)
      end

      private

      def construct_hyperlink(model)
        "/ws/#{model.workspace_id}/admin/form_fields/ticket#task_fields"
      end

      def fallback_url(workspace_id)
        "/ws/#{workspace_id}/admin/form_fields/ticket#task_fields"
      end
    end
  end
end
