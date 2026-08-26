# frozen_string_literal: true
class RemoveForgetUserSlowQueue < BaseWorker
  sidekiq_options queue: :remove_forget_user_slow_queue

  FORGET_USER = 'forget_user'.freeze

  def perform(args)
    BaseRedis.smembers(Redis::RedisKeys::FORGET_USER_SLOW_QUEUE_ACCOUNTS).each do |account_id|
      around_admin_shard_of(account_id) { |account| update_slow_queue(account) }
    rescue => e
      NewRelic::Agent.notice_error(e)
    ensure
      BaseRedis.srem(Redis::RedisKeys::FORGET_USER_SLOW_QUEUE_ACCOUNTS, account_id)
    end
  end

  private

  def update_slow_queue(account)
    account_additional_settings = account.account_additional_settings_from_cache
    slow_queues = account_additional_settings.additional_settings[:sidekiq_slow]
    return if slow_queues.nil? || !slow_queues.include?(FORGET_USER)
    if slow_queues.size > 1
      slow_queues.delete(FORGET_USER)
      account_additional_settings.additional_settings[:sidekiq_slow] = slow_queues
      account_additional_settings.save
    else
      account_additional_settings.additional_settings.delete(:sidekiq_slow)
      account_additional_settings.save
    end
  end
end
