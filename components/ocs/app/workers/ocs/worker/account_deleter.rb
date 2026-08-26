# frozen_string_literal: true

module Ocs
  module Worker
    class AccountDeleter < BaseWorker
      sidekiq_options queue: :ocs_sync, retry: 1

      def self.enqueue(account_id)
        GlobalSidekiqWorker.enqueue(self, account_id: account_id)
      end

      def perform(args)
        account_id = args[:account_id]
        UpdateAccount.update_status(account_id, 'DELETED')
        cleanup_data(account_id)
      end

      private

      def cleanup_data(account_id)
        shard = ShardMapping.lookup_with_account_id(account_id)
        return unless shard

        Sharding.run_on_shard(shard.shard_name) do
          Account.fetch_by_id(account_id).make_current
          clean_ocs_user(account_id)
          clean_ocs_groups(account_id)
        end
      end

      def clean_ocs_groups(account_id)
        Group.where(account_id: account_id).where.not(ocs_schedule_id: nil).find_each(batch_size: 100) do |group|
          group.ocs_schedule_id = nil
          group.save
        end
      end

      def clean_ocs_user(account_id)
        User.where(account_id: account_id).find_each(batch_size: 300) do |user|
          if user.ocs_in_sync?
            user.clear_ocs_in_sync
            user.update_columns(text_uc01: user.text_uc01)
          end
        end
      end
    end
  end
end
