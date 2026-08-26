# frozen_string_literal: true
# This report generates
# 1) accounts having mismatch in the Redis and DB counter
# 2) accounts having managed assets more than the subscribed licenses
# Also resets the redis key for such accounts
class Cmdb::AssetsCounterMismatchReport
  include Redis::OthersRedis

  def initialize(args = {})
    @mismatch_accounts = [] # format: [[account_id, domain, subscription, asset_limit, redis_count, db_count]]
    @identified_accounts = [ 62658, 79181, 94584, 105093, 110595, 149616, 162724, 207458, 210836, 215490, 217128, 221883, 224387, 226851, 227289, 227755, 229888, 235738, 237847, 246393, 265286, 271891, 319873, 325281, 344259, 353911, 355695, 372348, 385034, 401976, 402524, 406984, 408874, 409125, 430659, 483276, 508555, 225861, 248521, 269194, 303236, 355199, 388577, 444402, 463506, 230335, 313005, 423494, 341696 ]
    @email_recipients = args[:email_recipients]
  end

  def call
    Sharding.run_on_all_replicas do
      # unlimited asset plan accounts are not selected
      AccountIterator.each(joins: [:subscription, :itil_subscription, :features], conditions: ['(subscriptions.state = ? OR subscriptions.state = ?) AND itil_subscriptions.asset_limit is not null AND features.type = ? AND accounts.id not in (?)', 'trial', 'active', 'CmdbFeature', @identified_accounts]) do |account|
        next if !account.itam_asset_pricing_v2? && account.itam_advanced?
        redis_val = get_others_redis_key(Itil::RedisKeys::TOTAL_ASSETS % { account_id: account.id })
        db_count = account.itil_subscription.total_managed_assets.to_i
        reset_redis_counter(account, redis_val.to_i, db_count) if unstable_account?(account, redis_val, db_count)
      end
    end
    send_mail
  end

  private

  def unstable_account?(account, redis_val, db_count)
    redis_db_mismatch?(redis_val, db_count) || assets_limit_breached?(account, db_count)
  end

  def redis_db_mismatch?(redis_val, db_count)
    return false if redis_val.nil? # if redis value is nil, it means there is no managed assets activity in that account
    redis_val.to_i != db_count
  end

  def assets_limit_breached?(account, db_count)
    return false if account.subscription.trial?
    db_count > account.itil_subscription.asset_limit.to_i
  end

  def reset_redis_counter(account, redis_count, db_count)
    @mismatch_accounts << [account.id, account.full_domain, account.subscription.state, account.itil_subscription.asset_limit, redis_count, db_count, db_count - redis_count, account.itil_subscription.asset_limit.to_i - db_count]
    remove_others_redis_key(Itil::RedisKeys::TOTAL_ASSETS % { account_id: account.id }) # to sync Redis with DB
  end

  def construct_csv(csv_array)
    CSVBridge.generate { |csv| csv_array.each { |f| csv << f } }
  end

  def send_mail
    @mismatch_accounts.unshift([:account_id, :domain, :subscription, :asset_limit, :redis_count, :db_count, :db_vs_redis, :limit_vs_db])
    mail_args = { content: '<p>Please find the details attached</p>', to: @email_recipients.join(','), cc: '', subject: "[#{ CommonConstants::POD_NAME_REGION_MAP[PodConfig['CURRENT_POD']] }] Accounts with assets counter mismatch" }
    mail_args[:csvs] = { "mismatch_count_#{CommonConstants::POD_NAME_REGION_MAP[PodConfig['CURRENT_POD']]}.csv" => construct_csv(@mismatch_accounts) }
    CustomMailer.post(mail_args).deliver_custom
  end
end
# Cmdb::AssetsCounterMismatchReport.new({ email_recipients: ['email_id'] }).call
