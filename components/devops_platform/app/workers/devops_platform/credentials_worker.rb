# frozen_string_literal: true
module DevopsPlatform
  class CredentialsWorker < BaseWorker
    sidekiq_options queue: :devops_platform, retry: 3

    def perform(args)
      Rails.logger.info "Credential sync account_id #{Account.current.id} -> #{args}"
      DevopsPlatform::CredentialSyncService.call(args)
    end
  end
end
