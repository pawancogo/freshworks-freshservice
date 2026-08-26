# frozen_string_literal: true
class CheckForgetUserLoad < BaseWorker
  sidekiq_options queue: :check_forget_user_load

  FORGET_USER = 'forget_user'.freeze

  def perform(args)
    resp = invoke_lambda()
    return unless resp
    resp['account_ids'].each do |account_id|
      move_to_slow_queue(account_id)
    end
  end

  private

  def invoke_lambda
    begin
      resp = CloudAdapter::Lambda.invoke({payload: nil, function_name: AppConfig[:haystack_check_forget_user_lambda]}, {region: PodConfig['CURRENT_REGION']})
      return JSON.parse resp.payload.string
    rescue => e
      Rails.logger.info "Error while getting forget user data from haysatck, error is #{e.inspect}"
      NewRelic::Agent.notice_error(e)
      nil
    end
  end

  def move_to_slow_queue(account_id)
    begin
      Sharding.admin_select_shard_of(account_id) do
        account = Account.fetch_by_id(account_id).make_current
        account_additional_settings = account.account_additional_settings_from_cache
        slow_queues = account_additional_settings.additional_settings[:sidekiq_slow]
        return if slow_queues&.include?(FORGET_USER)
        slow_queues = slow_queues.append(FORGET_USER) rescue [FORGET_USER]
        account.account_additional_settings.additional_settings[:sidekiq_slow] = slow_queues
        account.account_additional_settings.save!
        BaseRedis.sadd(Redis::RedisKeys::FORGET_USER_SLOW_QUEUE_ACCOUNTS, account_id)
      end
    rescue ActiveRecord::RecordNotFound
      Rails.logger.info("Shard not found - #{account_id}")
    rescue => e
      Rails.logger.info("Error while updating slow_queue for #{account_id}, error is #{e.inspect}")
      NewRelic::Agent.notice_error(e)
    end
  end
end
