# frozen_string_literal: true

module Ticket
  module PirApprovalControllerConcern
    extend ActiveSupport::Concern

    def fetch_parent_object
      # Load ticket first (establishes shard context)
      fetch_parent_ticket
      return nil unless @parent_ticket

      # Load PIR from ticket association (automatically ensures PIR belongs to ticket)
      pir = @parent_ticket.post_incident_report
      return nil unless pir && pir.display_id == params[:post_incident_report_id].to_i

      pir
    end

    def fetch_parent_ticket
      @parent_ticket ||= current_account.tickets.find_by(display_id: params[:ticket_id])
    end

    def can_access_parent?
      fetch_parent_ticket
      return false unless @parent_ticket
      verify_ticket_permission(api_current_user, @parent_ticket, false) && verify_pir_permission(api_current_user, false)
    end

    def verify_pir_permission(user = api_current_user, should_throw_error = true)
      if pir_priv_check_req? && !can_manage_pir?
        Rails.logger.error "Params: #{params.inspect} User: #{user.id} doesn't have privilege to update PIR Approvals"
        render_request_error :access_denied, 403 if should_throw_error
        return false
      end
      true
    end

    def can_manage_pir?
      # Ticket is already loaded and has the same workspace_id as the PIR
      privilege?(:manage_post_incident_report, @parent_ticket)
    end

    # Skip PIR permission check for agent view and update controller/actions - manage tickets permission is enough
    # To be refactored
    def pir_priv_check_req?
      return false if controller_name.to_sym == :pir_approval_chains && action_name.to_sym == :index
      return false if controller_name.to_sym == :pir_approvals && action_name.to_sym == :update
      return true
    end
  end
end
