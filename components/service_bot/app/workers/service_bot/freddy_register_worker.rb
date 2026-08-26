# frozen_string_literal: true

# Registers the collab app with Freddy (Slack, GChat, etc.) via IntegrationServices::Services::Freddy::Updater.
module ServiceBot
  class FreddyRegisterWorker < BaseWorker
    sidekiq_options queue: :freshchannel_config, retry: 1

    def perform(args)
      register_freddy(args[:application_name])
    end

    private

    def register_freddy(application_name)
      IntegrationServices::Services::Freddy::Updater.new(action: :install, application_name: application_name).call
    end
  end
end
