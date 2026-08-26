# frozen_string_literal: true
class Software::ClearSaasAddonTrial < BaseWorker
  sidekiq_options queue: :destroy_cmdb

  include Itil::OthersRedis

  def perform(args)
    redis_key = Redis::RedisKeys::SAAS_ADDON_TRIAL_ACCOUNTS
    beginning_of_today = Date.today.to_time.to_i
    accounts = []
    trial_enabled_accounts = get_others_sorted_key(redis_key, beginning_of_today, beginning_of_today)
    trial_enabled_accounts.each do |account_id|
      acc_id = account_id.to_i
      begin
        Sharding.select_shard_of(acc_id) do
          account = Account.fetch_by_id(acc_id)
          next unless account
          account.make_current
          account.features.saas_app_management_trial.destroy # Feature Model will take care of removing dependent entries through callbacks
          remove_others_sorted_key(redis_key, acc_id)
          accounts << acc_id
        end
      rescue => e
        Rails.logger.error("Unable to clear saas_app_management_trial for acc: #{acc_id}; msg: #{e.message}")
      end
    end
    Rails.logger.info("saas_app_management_trial feature is removed from accounts #{accounts} ") if accounts.present?
  end
end
