# frozen_string_literal: true

module Csat
  class SurveyTriggerChannelDeactivationWorker < BaseWorker
    sidekiq_options queue: :survey_sync, retry: 1

    def perform(args)
      channel_type = { 'service_bot_slack' => 'SLACK', 'msteams' => 'TEAMS' }[args[:channel]]
      Account.current.workspaces_from_cache.each do |workspace|
        deactivate_survey_triggers(workspace, channel_type)
      end
    end

    private

    def deactivate_survey_triggers(workspace, channel_type)
      workspace.survey_triggers.where("JSON_CONTAINS(channels, ?, '$')", [{ 'type' => channel_type }].to_json).find_each(batch_size: Constants::TRIGGER_BATCH_LIMIT) do |survey_trigger|
        process_survey_trigger(survey_trigger, channel_type, workspace.account_id, workspace.display_id)
      end
    end

    def process_survey_trigger(survey_trigger, channel_type, account_id, workspace_id)
      channel = survey_trigger.channels.find { |ch| ch['type'] == channel_type }
      SidekiqWorker.enqueue(ChannelWorker, action: :delete, params: { workspace_id: workspace_id, survey_id: survey_trigger.survey_id, channels: [channel], channel_params: {} })
      survey_trigger.active = false if only_one_visible_channel?(survey_trigger)
      survey_trigger.channels.delete_if { |channel| channel['type'] == channel_type }
      survey_trigger.save
    end

    def only_one_visible_channel?(survey_trigger)
      survey_trigger.channels.reject { |ch| ch['hidden'] }.one?
    end
  end
end
