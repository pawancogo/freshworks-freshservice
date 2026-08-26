# frozen_string_literal: true
class FreddySyncBots < BaseWorker
  sidekiq_options queue: :fs_bot

  def perform(args)
    IntegrationServices::Services::Freddy::Updater.new.call
  end
end
