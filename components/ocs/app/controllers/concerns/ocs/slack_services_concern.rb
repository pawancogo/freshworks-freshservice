# frozen_string_literal: true

module Ocs
  module SlackServicesConcern
    extend ActiveSupport::Concern

    included do
      before_action :validate_slack, only: [:notify_slack, :process_slack]
    end

    # POST api/channel/internal/ocs/tickets/{ticket_id}/notify-slack
    def notify_slack
      enqueue_notification_handler(:slack, :ticket_created_notification)
      head :accepted
    end

    # PUT api/channel/internal/ocs/tickets/{ticket_id}/process-slack
    def process_slack
      enqueue_response_handler(:slack, :ticket_updated_notification, update_slack_permitted_params)
      head :accepted
    end

    private

    # slack channel methods
    def validate_slack
      return if servicebot_slack_enabled?
      render_base_error('slack is not installed or enabled', :forbidden)
    end

    def servicebot_slack_enabled?
      current_account.installed_app_data(:service_bot_slack)
    end

    def update_slack_permitted_params
      params.require(cname).permit(:notification_type, :action_id, :performed_by, :performer_response_url, :notify_to)
    end
  end
end
