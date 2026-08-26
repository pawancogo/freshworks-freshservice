# frozen_string_literal: true

# service_bot_slack push notifications worker
class ServiceBot::ServiceBotNotificationsWorker < BaseWorker
  sidekiq_options queue: :freshchannel_message

  include ServiceBot::ChannelConstants

  def perform(args)
    args.deep_symbolize_keys!
    CHANNEL_HANDLER[args[:channel_type]].new(config_name: args[:config_name],
                                         object_id: args[:object_id],
                                         options: args[:options] || {}).call
    track_metrics(args)
  end

  private

  def track_metrics(args)
    VirtualAgent::Metrics.new(type: args[:config_name], params: args, source: VA_METRICS_CHANNEL_NAME[args[:channel_type]]).call
  end
end
