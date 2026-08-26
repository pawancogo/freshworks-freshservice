# frozen_string_literal: true

module Ocs
  module MsTeamsServicesConcern
    extend ActiveSupport::Concern

    included do
      before_action :validate_teams, only:[:notify_teams, :process_teams]
      before_action :update_teams_permitted_params, only: [:process_teams]
    end

    # POST api/channel/internal/ocs/tickets/{ticket_id}/notify-teams
    def notify_teams
      enqueue_notification_handler(:ms_teams, :ticket_created_notification_msteams)
      head :accepted
    end

    # PUT api/channel/internal/ocs/tickets/{ticket_id}/process-teams
    def process_teams
      enqueue_response_handler(:ms_teams, :ticket_updated_notification_msteams, update_teams_permitted_params)
      head :accepted
    end

    private

    def validate_teams
      return if servicebot_teams_enabled?
      render_base_error('ms-teams is not installed or enabled', :forbidden)
    end

    def servicebot_teams_enabled?
      current_account.installed_app_data(:msteams)
    end

    def update_teams_permitted_params
      Rails.logger.info("update_teams_permitted_params - params: #{params}")
      params.require(cname).permit(permitted_fields)
    end

    def permitted_fields
      [:notification_type, :action_id, :performed_by, :performer_action_reply_to_id, :shift_name, :action_response_code, :already_escalated_user_name]
    end

    def response_handler_args_teams(hsh, permitted_params)
      hsh[:performer_action_reply_to_id] = permitted_params[:performer_action_reply_to_id]
      hsh[:shift_name] = permitted_params[:shift_name]
      hsh[:action_response_code] = permitted_params[:action_response_code]
      hsh[:already_escalated_user_name] = permitted_params[:already_escalated_user_name]
    end
  end
end
