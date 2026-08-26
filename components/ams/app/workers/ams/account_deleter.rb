# frozen_string_literal: true

module Ams
  class AccountDeleter < BaseWorker
    sidekiq_options queue: :ams_sync, retry: 3

    def self.enqueue
      GlobalSidekiqWorker.enqueue(self, ams_config: ams_config, account_id: ::Account.current.id)
    end

    def perform(args)
      account_id = args[:account_id]
      if ShardMapping.lookup_with_account_id(account_id)
        Sharding.admin_select_shard_of(account_id) do
          Account.fetch_by_id(account_id).make_current
          DeleteAccountService.new.perform(args)
        end
      else
        DeleteAccountService.new.perform(args)
      end
    end

    private

    def self.ams_config
      # Config might not exist for non-ams Workspaces, so we make use of account level config
      # All ams config will have the same url and secret.
      Ams.account_config.config
    end
  end
end
