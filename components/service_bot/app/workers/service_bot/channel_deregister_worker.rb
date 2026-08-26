# frozen_string_literal: true

# Deregisters Service Bot channels with Freshchannel (Slack / GChat) and optionally
# uninstalls the app in Freddy — replaces SlackDeregisterWorker + GchatDeregisterWorker.
module ServiceBot
  class ChannelDeregisterWorker < BaseWorker
    sidekiq_options queue: :freshchannel_config, retry: 1

    # @param args [Hash] :configs (installed app / integrated resource configs),
    #   :channel — :slack or :gchat (selects SERVICE_BOT_CONFIG auth + channel_id resolution),
    #   :application_name — optional; when present, runs Freddy uninstall (GChat today).
    def perform(args)
      args = args.with_indifferent_access
      configs = args[:configs]
      channel_key = args[:channel].to_s.to_sym
      channel_id = resolve_channel_id(configs, channel_key)

      deregister_freshchannels(channel_id, channel_key)
      deregister_freddy(args[:application_name]) if args[:application_name].present?
    end

    private

    def resolve_channel_id(configs, channel_key)
      c = configs&.with_indifferent_access || {}
      if channel_key == :slack
        c[:channel_id] || c.dig(:inputs, :channel_id)
      else
        c[:channel_id]
      end
    end

    def deregister_freshchannels(channel_id, channel_key)
      IntegrationServices::Services::Freshchannel::ChannelDeregisterer.new(
        channel_id: channel_id,
        host: SERVICE_BOT_CONFIG[:freshchannel][:host],
        token: SERVICE_BOT_CONFIG[channel_key][:authorization]
      ).call
    end

    def deregister_freddy(application_name)
      IntegrationServices::Services::Freddy::Updater.new(action: :uninstall, application_name: application_name).call
    rescue StandardError => e
      Rails.logger.error("ServiceBot: Freddy uninstall failed (#{application_name}): #{e.message}")
      NewRelic::Agent.notice_error(e)
    end
  end
end
