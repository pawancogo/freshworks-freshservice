class DayPassConfig < ApplicationRecord
  include Redis::OthersRedis

  self.primary_key = :id
  belongs_to_account

  RECHARGE_THRESHOLD = 3
  MAX_FAILED_ATTEMPTS = 5
  VALID_QUANTITIES = [5, 10, 25, 50]

  def grant_day_pass(user, params)
    # Need to revisit about the right place.
    Time.zone = user.time_zone # fix for first time logging users in order to avoid taking account time zone for cases where both of them are different
    start_time = DayPassUsage.start_time
    redis_key = day_pass_redis_key(user.id, start_time)

    begin
      return available_passes > 0 unless $redis_others.sadd(redis_key, true)
      $redis_others.expire(redis_key, 15)
      SidekiqWorker.enqueue(DayPassAutoRecharge, { id: id }) if !max_attempts_reached? and available_passes <= RECHARGE_THRESHOLD
      Sharding.run_on_primary do
        if available_passes > 0
          # 1. Decrement available passes in day_pass_configs.
          self.class.connection.execute("update day_pass_configs set available_passes=(available_passes - 1) where id=#{id}")
          # 2. Extract useful params. Useless stuff with the current approach.
          usage_info = { params: {controller: params["controller"], action: params["action"]  } }
          usage_info[:params][:id] = params[:id] if params[:id]

          # 3. Create the day pass and return
          user.day_pass_usages.create(available_passes: reload.available_passes, granted_on: start_time, usage_info: usage_info)
        end
      end
    rescue => e
      Rails.logger.error "error occured while granting day pass: #{e.message}"
    end
  end
  
  def try_auto_recharge
    return unless auto_recharge && available_passes <= RECHARGE_THRESHOLD &&
        account.subscription.active?

    buy_now recharge_quantity, account.system_user_from_cache.id, :auto_recharge
  end

  def buy_now(quantity, user_id, source)
    begin
      raise StandardError.new('Invalid purchase quantity') unless VALID_QUANTITIES.include? quantity
      response = Billing::Service::AddonService.invoices_charge_addon(quantity, Account.current.subscription_from_cache.daypass_addon_id)
      response = JSON.parse(response.body)
    rescue Exception => e
      failed_purchase(quantity, user_id, source, e)
    end

    successful_purchase(quantity, user_id, source) if response
    response
  end

  def successful_purchase(quantity, user_id, source)
    self.class.connection.execute(
        %(update day_pass_configs set available_passes =
        (available_passes + #{ActiveRecord::Base.sanitize_sql(quantity)}) where id=#{id}))
    account.day_pass_purchases.create(
      available_passes: reload.available_passes,
      paid_with: DayPassPurchase::PAID_WITH[:credit_card],
      status: DayPassPurchase::STATUS[:success],
      quantity_purchased: quantity,
      source: DayPassPurchase::SOURCE_BY_NAME[source || :system],
      performed_by: user_id || account.system_user_from_cache.id
    )
  end

  def failed_purchase(quantity, user_id, source, error)
    update_failure_count if source != :freshops
    status_message = error.is_a?(StandardError) ? error.message : error.error_code
    account.day_pass_purchases.create(
      available_passes: reload.available_passes,
      paid_with: DayPassPurchase::PAID_WITH[:credit_card],
      status: DayPassPurchase::STATUS[:failure],
      quantity_purchased: quantity,
      status_message: status_message,
      source: DayPassPurchase::SOURCE_BY_NAME[source || :system],
      performed_by: user_id || account.system_user_from_cache.id
    )
  end

  def are_passes_available?
    available_passes > 0
  end

  private

  def day_pass_redis_key(user_id, day_start_time)
    Redis::RedisKeys::DAY_PASS_REQUEST_TOKEN % {account_id: account.id, user_id: user_id, granted_on: day_start_time}
  end

  def max_attempts_reached?
      get_others_redis_key(credit_card_failure_key(account)).to_i >= MAX_FAILED_ATTEMPTS
    end

    def update_failure_count
      failed_count = increment_others_redis(credit_card_failure_key(account))
      if failed_count == 1
        UserNotifier.failure_transaction_notifier(account.admin_email, {:available_passes => available_passes, :domain => account.full_domain,
         :admin_name => account.admin_first_name, :card_details => account.subscription.card_number}).deliver_custom
        set_others_redis_expiry(credit_card_failure_key(account), 1.day)
      end
    end

    def credit_card_failure_key(account)
      Redis::RedisKeys::CARD_FAILURE_COUNT % {account_id: account.id}
    end
end
