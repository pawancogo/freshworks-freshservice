# frozen_string_literal: true
class UpdateModuleCounter < BaseWorker
  sidekiq_options queue: :update_module_counter, retry: 2

  MODULE_KEY_MAPPING = {
    'user': :account_user_counter
  }

  def perform(args)
    key = Redis::RedisKeys.key(MODULE_KEY_MAPPING[args[:module].to_sym], Account.current.id)
    case args[:action]
      when 'incr'
        BaseRedis::SpamWatcher.incr_key(key)
      when 'decr'
        BaseRedis::SpamWatcher.decr_key(key)
    end
  end
end
