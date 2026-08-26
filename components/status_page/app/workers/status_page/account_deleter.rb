# frozen_string_literal: true

module StatusPage
  class AccountDeleter < BaseWorker
    sidekiq_options queue: :status_page_cleanup, retry: 3

    def self.enqueue(status_page_account_id)
      GlobalSidekiqWorker.enqueue(self, status_page_account_id: status_page_account_id)
    end

    def perform(args)
      DeleteAccountService.call(status_page_account_id: args[:status_page_account_id])
    end
  end
end
