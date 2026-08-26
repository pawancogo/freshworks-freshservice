# frozen_string_literal: true

class IntegrationServices::Services::ServiceBot::EventHandlers::UserAppConnected
  def initialize(input = {})
    @params = input[:params]
    @application = input[:application]
  end

  def call
    SidekiqWorker.enqueue(::ServiceBot::ServiceBotNotificationsWorker, {
      config_name: :welcome_message,
      options: { notifier_id: User.current.id , workspace_id: @params[:client][:channel_unique_id]},
      channel_type: ::ServiceBot::ChannelConstants::CHANNEL_NAME[@params[:channel_type]]
    })
  end
end
