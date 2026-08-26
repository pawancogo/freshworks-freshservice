# frozen_string_literal: true

module Admin
  class DkimConfigRecords < BaseWorker
    sidekiq_options queue: :custom_mailbox_status_poller, retry: 1

    def perform(args)
      DkimConfigService.call(domain: args[:domain], action: :delete, account_id: args[:account_id])
    end
  end
end
