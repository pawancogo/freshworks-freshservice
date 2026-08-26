# frozen_string_literal: true

class ServiceBot::PublishToConsumers < BaseWorker
  sidekiq_options queue: :freshchannel_config, retry: 1

  SERVICEBOT_CONSUMERS = {
    'freshchannel' => IntegrationServices::Services::Freshchannel::AccountUpdater,
    'freshconnect' => IntegrationServices::Services::Freshconnect::AccountUpdater,
    'freshchannel_org_update' => IntegrationServices::Services::Freshchannel::OrgIdUpdater
  }

  def perform(args)
    args[:consumers].each do |consumer|
      SERVICEBOT_CONSUMERS[consumer].new(params: args).call
    end
  end
end
