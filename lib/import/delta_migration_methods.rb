# frozen_string_literal: true
module Import
  module DeltaMigrationMethods
    def delta_migration_key(account_id = Account.current.id)
      @delta_migration_key ||= Redis::RedisKeys.key(:delta_migration_enabled, account_id)
    end

    def disable_delta_migration(account_id = Account.current.id) # incase, previously enabled in earlier migration
      BaseRedis::SpamWatcher.remove_key(delta_migration_key(account_id))
    end

    def enable_delta_migration(account_id = Account.current.id)
      BaseRedis::SpamWatcher.set_key(delta_migration_key(account_id), true)
    end

    def delta_migration_enabled?(account_id = Account.current.id)
      BaseRedis::SpamWatcher.key_exists?(delta_migration_key(account_id))
    end
  end
end
