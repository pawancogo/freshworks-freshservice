# frozen_string_literal: true

class Handler::MeteringHandler
  include Metering::Constants

  def initialize(mod, trans_count = 0, unit = 0)
    @mod = mod
    @unit = unit
    @trans_count = ( (unit.present? && unit != 0 ) ? total_trans_count_for_unit(unit) : trans_count )
  end

  def calculate_cost
    subscription_currency = Account.current.subscription_from_cache.subscription_currency_id
    @unit * USAGE_RATE[@mod][:price_per_pack][subscription_currency]
  end

  def usage_detail
    total_count = total_trans_count
    used_count = used_trans_count
    comsumption_per = (total_count != 0) ? (( used_count * 100 ) / total_count) : 0
    left_trans = total_count - used_count
    {total_trans: total_count, used_trans: used_count, comsumption_per: comsumption_per, left_trabs: left_trans}
  end

  def permitted?
    return true if used_trans_count < total_trans_count
    Rails.logger.info("#{@mod} transaction limit reached for account_id #{Account.current.id}")
    return false
  end

  def increment_usage_count(output_status)
    return if output_status == ERROR_STATUS[@mod.to_sym]
    safe_send("#{@mod}_increment_count")
  end

  def check_and_send_mail(notifier)
    per_usage = check_trans_threshold
    send_threshold_email(per_usage, notifier) if per_usage.present? && can_send_email? && threshold_email_enabled_for_account?
    Rails.logger.info("current threshold reached for module: #{@mod} and account id: #{Account.current.id} is #{per_usage}%") if per_usage.present?
  end

  def webrequest_increment_count
    redis_key = redis_key(:webreq_used_transaction_count)
    BaseRedis.set_key_and_expiry(redis_key, 0, 1.month.seconds) unless BaseRedis.key_exists?(redis_key) # monthly transaction limit
    increment_key(redis_key)
    check_and_send_mail(:trans_threshold_notifier_localized)
  end

  def orchestration_increment_count
    redis_key = redis_key(:used_transaction_count)
    increment_key(redis_key)
    check_and_send_mail(:trans_threshold_notifier_localized)
  end

  def update_trans_count(key)
    redis_key = redis_key(key)
    set_trans_count(redis_key, @trans_count)
  end

  def reset_trans_count(key)
    redis_key = redis_key(key)
    set_trans_count(redis_key, 0)
  end

  def remaining_trans_count(is_changed = :activated, old_subscription = nil)
    new_subscription = Account.current.subscription
    return FREE_UNIT[@mod][:trial] unless new_subscription.active? || is_changed == :cancelled || is_changed == :invoice_generated
    if is_changed == :changed || is_changed == :activated || is_changed == :invoice_generated
      changed_trans_count(old_subscription, new_subscription)
    elsif is_changed == :cancelled
      return 0
    elsif is_changed == :reactivated || is_changed == :renewed
      reactivated_trans_count(new_subscription)
    end
  end

  def used_trans_count
    used_redis_key = redis_key(NODE_MAPPING[@mod.to_sym][:used])
    trans_count(used_redis_key)
  end

  def total_trans_count
    safe_send("#{@mod}_total_trans_count")
  end

  def webrequest_total_trans_count
    plan_name = (Account.current.is_sandbox? || Account.current.im_sandbox?) ? :sandbox : Account.current.plan_name.to_s.camelcase.to_sym
    WEBREQUEST_TRANSACTION_LIMIT[plan_name]
  end

  def orchestration_total_trans_count
    total_redis_key = redis_key(:total_transaction)
    trans_count(total_redis_key)
  end

  def check_trans_threshold
    usage_details = usage_detail
    used_trans_count, total_trans_count = usage_details[:used_trans], usage_details[:total_trans]
    return false if used_trans_count == 0 || total_trans_count == 0
    @per_trans = (used_trans_count * 100) / total_trans_count
    @action_failed = false if @per_trans >= 100
    return @per_trans if @per_trans.in?(BANNER_THRESHOLD_LIMIT[@mod.to_sym])
  end

  def can_send_email?
    # Include thresholds in LIMIT_THRESHOLD_EMAILS for which only one email to be sent upon reaching threshold
    return true unless @per_trans.in?(LIMIT_THRESHOLD_EMAILS.fetch(@mod.to_sym, []))
    usage_details = usage_detail
    used_trans_count, total_trans_count = usage_details[:used_trans], usage_details[:total_trans]
    (used_trans_count * 100) % total_trans_count == 0
  end

  def threshold_email_enabled_for_account?
    return true unless @mod.to_sym == :webrequest
    redis_key = redis_key(NODE_MAPPING[@mod.to_sym][:email_disabled])
    value = !BaseRedis.get_key(redis_key)
    Rails.logger.info("#{@mod} threshold mails are in #{value ? "enabled" : "disabled"} state for account #{Account.current.id}")
    value
  end

  private

  def e_signature_increment_count
    redis_key = redis_key(:e_signature_used_transaction_count) # monthly transaction limit
    increment_key(redis_key)
    esign_usage_threshold
    Rails.logger.info("Esign usage for account_id #{Account.current.id} - #{Metering::Helper.metering_method(:e_signature, :usage_detail)}")
  end

  def esign_usage_threshold
    data = Metering::Helper.metering_method(:e_signature, :usage_detail)
    per_trans = data[:comsumption_per]
    return unless !(data[:used_trans] == 0 || data[:total_trans] == 0) && per_trans.in?(THRESHOLD_LIMIT[@mod.to_sym])
    send_threshold_email(per_trans, :trans_esign_usage_notifier)
  end

  def e_signature_total_trans_count
    total_redis_key = redis_key(:total_transaction)
    trans_count(total_redis_key)
  end

  def get_plan_name
    (Account.current.is_sandbox? || Account.current.im_sandbox?) ? :sandbox : Account.current.plan_name.to_s.camelcase.to_sym
  end

  def changed_trans_count(old_subscription = nil, new_subscription)
    return 0 if Account.current.is_sandbox? || Account.current.im_sandbox?
    if change_in_same_plan?(old_subscription, new_subscription)
      handle_same_plan_change(old_subscription, new_subscription)
    else
      handle_other_plan_change(old_subscription, new_subscription)
    end
  end

  def reactivated_trans_count(subscription)
    # Addon is always zero in case of reactivated
    total_free_trans(subscription) + @trans_count
  end

  def total_trans_count_for_unit(unit)
    return FREE_UNIT[@mod][:sandbox] if (Account.current.is_sandbox? || Account.current.im_sandbox?)
    (USAGE_RATE[@mod][:trans_count_allowed] * unit) + total_free_trans(Account.current.subscription)
  end

  def redis_key(key)
    Redis::RedisKeys.multi_key(key, Account.current.id, @mod)
  end

  def set_trans_count(key, count)
    BaseRedis.set_key(key, count)
  end

  def trans_count(key)
    BaseRedis.get_key(key)&.to_i || 0
  end

  def increment_key(key)
    BaseRedis.incrby(key, 1)
  end

  def send_threshold_email(usage_per, threshold_notifier)
    account_admin = Account.current.account_managers
    account_admin.where(email: account_admin.map(&:email)).group_by(&:language).each do |locale, agents|
      UserNotifier.send_with_sidekiq(threshold_notifier, Account.current, usage_per, @mod.to_s.titleize, {
        to_emails: agents.map(&:email),
        language: locale,
        module: @mod.to_s
      })
    end
  end

  def total_free_trans(subscription)
    plan_name = Account.current.plan_name.to_s.camelcase.to_sym
    FREE_UNIT[@mod][plan_name] * subscription.renewal_period
  end

  def change_in_same_plan?(old_subscription, new_subscription)
    old_subscription.present? && old_subscription.subscription_plan_id == new_subscription.subscription_plan_id && old_subscription.renewal_period == new_subscription.renewal_period
  end

  def transaction_limit(subscription, mod)
    return 0 unless subscription.present?
    limit = subscription.transaction_limit || {}
    limit[mod.to_s] || 0
  end

  def handle_same_plan_change(old_subscription, new_subscription)
    removed_addon = transaction_limit(old_subscription, @mod) - transaction_limit(new_subscription, @mod)
    # @trans_count is set when addon is added
    if old_subscription.state != new_subscription.state
      total_free_trans(new_subscription) + @trans_count
    elsif @trans_count.blank? && removed_addon > 0
      total_trans_count - (removed_addon * USAGE_RATE[@mod][:trans_count_allowed])
    else
      total_trans_count + @trans_count
    end
  end

  def handle_other_plan_change(old_subscription, new_subscription)
    remaining_count = (old_subscription.present? && old_subscription.active?) ? (total_trans_count - used_trans_count) : 0
    add_on_trans = transaction_limit(old_subscription, @mod) * USAGE_RATE[@mod][:trans_count_allowed]
    if add_on_trans == 0 || remaining_count <= 0
      remaining_count = 0
    elsif remaining_count > add_on_trans
      remaining_count = add_on_trans
    end
    total_free_trans(new_subscription) + @trans_count + remaining_count
  end
end
