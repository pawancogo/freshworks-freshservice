# frozen_string_literal: true
module ServiceBot
  class LoadingIntentWorker < BaseWorker
    sidekiq_options queue: :freshchannel_config, retry: 1

    ACTION_HANDLERS = {
      MS_TEAMS: ServiceBot::Msteams::LoadingIntentHandler,
      SLACK: ServiceBot::Slack::LoadingIntentHandler,
      GCHAT: ServiceBot::Gchat::LoadingIntentHandler
    }.with_indifferent_access

    def perform(args)
      set_current_user(args)
      channel = channel_type(args[:params])
      if Account.current.mee_msteams_streaming? && channel == 'MS_TEAMS' ||
         Account.current.mee_slack_streaming? && channel == 'SLACK' ||
         channel == 'GCHAT'
        sleep(ServiceBot.const_get("LOADING_DELAY_#{channel}"))
      else
        sleep(ServiceBot::LOADING_DELAY)
      end
      ACTION_HANDLERS[channel].new(params: args[:params]).call
    end

    def channel_type(params)
      params.dig('channel_context', 'channel_type') || params.dig('channel_context', 'channel_params', 'channelType')
    end
  end
end
