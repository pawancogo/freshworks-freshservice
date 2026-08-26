# frozen_string_literal: true

module Integrations
  class ZoomDeregisterWorker < BaseWorker
    sidekiq_options queue: :freshchannel_config, retry: 1

    def perform(args)
      deregister_freshchannels(args[:channel_id])
    end

    private

    def deregister_freshchannels(channel_id)
      IntegrationServices::Services::Freshchannel::ChannelDeregisterer.new(
        channel_id: channel_id,
        host: SERVICE_BOT_CONFIG[:zoom][:host],
        token: SERVICE_BOT_CONFIG[:zoom][:authorization]
      ).call
    end
  end
end
