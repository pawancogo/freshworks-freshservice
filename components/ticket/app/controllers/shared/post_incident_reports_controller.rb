# frozen_string_literal: true

module Shared
  class PostIncidentReportsController < ApplicationController
    skip_before_action :check_privilege

    before_action :require_authentication
    before_action :load_pir
    before_action :check_visibility
    before_action :redirect_based_on_access

    def show
      # This method should not be reached as redirect happens in before_action
    end

    private

    def require_authentication
      # Uses access_denied from lib/helpdesk_system.rb
      # Behavior depends on request format:
      # - HTML/Browser: Stores current URL in session[:return_to], redirects to login page,
      #   and after login redirects back via redirect_back_or_default
      # - JSON/API: Returns 401 with {require_login: true} (does NOT store location)
      access_denied unless current_user
    end

    def load_pir
      # Find PIR by access_token (only published PIRs are accessible)
      published_state = Helpdesk::PostIncidentReport.states[:published]
      @pir = Helpdesk::PostIncidentReport
             .includes(ticket: :group)
             .where(state: published_state)
             .find_by(access_token: params[:access_token])

      return if @pir

      # Log and return 404 JSON if not found
      Rails.logger.info("[PIR Share] PIR not found - access_token: #{params[:access_token]}, published_state: #{published_state}")
      render json: { errors: 'PIR not found' }, status: :not_found
      false
    end

    def check_visibility
      # Check secret groups (if ticket is in restricted group)
      return unless current_account.secret_groups_enabled? &&
                    @pir.ticket.group_id.present? &&
                    @pir.ticket.group.restricted

      # User must be in the group OR have explicit share subscription
      has_access = (
        current_user.unaccessible_group_ids_to_user.exclude?(@pir.ticket.group_id) ||
        explicit_share?
      )

      return if has_access

      render json: { errors: "You don't have permission to view this PIR" },
             status: :forbidden
      false
    end

    def redirect_based_on_access
      if check_agent_scope?
        # Agent with permission -> redirect to agent portal
        agent_url = "#{current_account.full_url}/a/tickets/#{@pir.ticket.display_id}/post-incident-report"
        redirect_to agent_url, status: :found
      elsif check_requester_scope?
        # Requester with active share -> redirect to requester portal
        requester_url = "#{current_account.full_url}/support/post-incident-reports/#{@pir.display_id}"
        redirect_to requester_url, status: :found
      else
        # No access
        render json: { errors: "You don't have permission to view this PIR" },
               status: :forbidden
      end
    end

    def check_agent_scope?
      # has_ticket_permission? checks manage_tickets privilege with proper scope/workspace
      current_user && current_user.agent? && current_user.has_ticket_permission?(@pir.ticket)
    end

    def check_requester_scope?
      explicit_share?
    end

    def explicit_share?
      @has_explicit_share ||= @pir.sharers.exists?(user_id: current_user.id)
    end
  end
end
