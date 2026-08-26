# frozen_string_literal: true

module Approval
  module HandlerHelper
    def approvable_access?
      if parent_obj.is_a?(Itil::Change)
        User.current.has_change_permission?(parent_obj)
      elsif parent_obj.is_a?(Helpdesk::PostIncidentReport)
        User.current.privilege?(:manage_tickets) # Assuming PIRs are managed under ticket privileges, for cancel action we need to manage PIR which is handled in controller
      else
        User.current.has_ticket_permission?(parent_obj) && !(!parent_obj.archive_ticket? && parent_obj.schema_less_ticket.try(:trashed))
      end
    end

    def cancellation_privilege_present?
      if parent_obj.is_a?(Itil::Change)
        return User.current.privilege?(:cancel_change_approvals) if Account.current.parallel_approvals?

        User.current.privilege?(:admin_tasks) || User.current.privilege?(:delete_changes, @item)
      elsif parent_obj.is_a?(Helpdesk::PostIncidentReport)
        User.current.privilege?(:manage_post_incident_report)
      else
        User.current.is_admin? || User.current.is_account_admin? || User.current.privilege?(:cancel_ticket_approvals)
      end
    end

    def parent_type
      parent_obj.is_a?(Helpdesk::Archived::Ticket) ? 'Helpdesk::ArchivedDB::Ticket' : parent_obj.class.to_s
    end
  end
end
