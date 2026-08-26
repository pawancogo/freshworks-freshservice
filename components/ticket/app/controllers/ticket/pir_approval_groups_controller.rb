# frozen_string_literal: true

module Ticket
  class PirApprovalGroupsController < Itil::ApiApprovalGroupsController
    include Ticket::TicketConcern
    include Ticket::PirApprovalControllerConcern

    before_action :validate_notified_to_users, only: [:create]

    private

    def validate_notified_to_users
      notified_to_ids = (params[:approval_groups] || []).flat_map { |group| group[:notified_to] || [] }
      invalid_reviewers_ids = notified_to_ids.reject do |user_id|
        user = current_account.users.find_by(id: user_id)
        user && user.privilege?(:review_post_incident_report)
      end
      render_request_error(:invalid_user, 422, message: "User(s) #{invalid_reviewers_ids.join(', ')} do not have review_post_incident_report privilege") if invalid_reviewers_ids.any?
    end

    def notification_type
      EmailNotification::PIR_APPROVAL
    end

    def cancel_permission?
      privilege?(:manage_post_incident_report)
    end
  end
end
