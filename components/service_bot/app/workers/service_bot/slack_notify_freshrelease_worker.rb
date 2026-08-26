# frozen_string_literal: true

class ServiceBot::SlackNotifyFreshreleaseWorker < BaseWorker
  sidekiq_options queue: :freshrelease, retry: 1

  def perform(args)
    IntegrationServices::Services::Freshrelease::SlackNotifier.new(args).call
  end
end
