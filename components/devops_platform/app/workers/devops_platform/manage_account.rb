# frozen_string_literal: true
module DevopsPlatform
  class ManageAccount < BaseWorker
    sidekiq_options queue: :devops_platform, retry: 3

    def perform(args)
      DevopsPlatform::AccountService.call(account_id: args[:account_id],
                                          operation: args[:operation],
                                          account_domain: args[:account_domain],
                                          payload: (args[:payload] || {})
                                          )
    end
  end
end
