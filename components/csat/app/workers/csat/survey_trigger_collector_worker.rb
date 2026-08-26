# frozen_string_literal: true

module Csat
  class SurveyTriggerCollectorWorker < BaseWorker
    include SurveyServHelper
    include ChannelServiceHelper
    sidekiq_options queue: :survey_sync, retry: 1
    attr_reader :workspace_id, :request_params, :email_channel_info, :account_id

    def perform(args)
      @workspace_id = args[:workspace_id]
      @account_id = current_account.id
      set_current_workspace(@workspace_id)
      set_system_user
      scheduled_collector_email_channel_update
    end

    private

    def scheduled_collector_email_channel_update
      email_config = Workspace.current.primary_email_config || current_account.primary_email_config
      @email_channel_info = get_email_channel_config_info(email_config)
      @request_params = { 'channel_params' => {} }
      fetch_triggers.find_each(batch_size: Constants::TRIGGER_BATCH_LIMIT) do |survey_trigger|
        request_params['survey_id'] = survey_trigger.survey_id
        request_params['channel_params'] = survey_trigger.trigger_channel_params # TODO: Logic to be removed once patch API supported by survey serv team
        channel_hash = survey_trigger.channels.detect { |channel| channel['type'].eql?(Constants::EMAIL_CHANNEL) }
        process_channel(channel_hash, Constants::UPDATE)
      end
    end

    def fetch_triggers
      workspace_ids = [workspace_id]
      workspace_ids << Workspace::GLOBAL_WORKSPACE_DISPLAY_ID if Workspace.primary_workspace.display_id.eql?(workspace_id)
      current_account.survey_triggers.where("workspace_id in (?) AND JSON_CONTAINS(channels, ?, '$')", workspace_ids, [{ 'type' => "#{Constants::EMAIL_CHANNEL}" }].to_json)
    end

    def current_account
      @current_account ||= Account.current
    end

    def current_user
      User.current
    end
  end
end
