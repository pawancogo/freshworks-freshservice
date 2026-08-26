# frozen_string_literal: true
module FreshidConcerns
  module Syncable
    extend ActiveSupport::Concern

    included do
      after_save :sync_extensions_fid

      def sync_extensions_fid(action = nil)
        return if BaseRedis.get_key(Redis::RedisKeys::AMS_USER_ACCOUNT_ENABLED) == 'disabled'
        return if skip_fid_sync

        action ||= transaction_type
        Freshid::V2::Extensions::Factory.for(self.class.name, {}).sync_extensions(self, action)
      rescue => e
        Rails.logger.error "Error syncing Freshid extensions in sync_extensions_fid: #{e.message}\nBacktrace -\n#{e.backtrace.join("\n")}"
      end

      def skip_fid_sync
        RequestStore.store[:aloha_signup] || BaseRedis.key_exists?(Redis::RedisKeys::SIGNUP_VIA_ALOHA % { account_id: Account.current&.id })
      end
    end
  end
end
