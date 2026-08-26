# frozen_string_literal: true
class ServiceBot::Msteams::OauthV2MigrationNotificationWorker < BaseWorker
  sidekiq_options queue: :scheduler

  def perform(_args)
    ServiceBot::Msteams::NotifyUpgradeToAdmins.new.call
  end
end
