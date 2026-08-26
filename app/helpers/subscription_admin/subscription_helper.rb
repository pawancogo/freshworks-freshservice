# frozen_string_literal: true
module SubscriptionAdmin
  module SubscriptionHelper

  INVOICE_GRACE_PERIOD = 15.days

  def is_admin
    current_user && current_user.privilege?(:manage_account)
  end

  def is_restricted
    current_account.subscription_from_cache.restricted?
  end

  def is_requester
    !current_user&.agent?
  end

  def show_payment_banner
    return false unless is_admin
    true if (account_additional_settings[:pmt_banner_enabled] && !current_account.pmt_due_banner_disabled?) || is_restricted
  end

  def payment_banner_content
    return I18n.t('admin_payment_due_error') if is_restricted
    banner_content = online_customer? ? I18n.t('agent_payment_due_banner_error', email: Billing::Constants::ONLINE_EMAIL) : I18n.t('offline_payment_due_banner_error', email: Billing::Constants::OFFLINE_EMAIL)
    banner_content
  end

  def show_cancel_banner
    current_account.account_cancel_revertible_key_exists? && is_admin
  end

  def show_freddy_banner
    is_admin && freddy_banner_enabled? && active?
  end

  def show_downgrade_request_banner
    account_additional_settings[Ubx::Constants::SUB_CHANGES_SCHEDULED] && is_admin && (current_account.subscription_from_cache.next_renewal_at.to_i - Time.now.to_i) < INVOICE_GRACE_PERIOD.to_i
  end

  def freddy_banner_enabled?
    current_account.freddy_copilot_addon? && current_account.redis_key_exists?(:freddy_banner)
  end

  def non_admin_downgrade_banner?
    !!(account_additional_settings[Ubx::Constants::DOWNGRADE_REQUEST] && (current_account.subscription_from_cache.next_renewal_at.to_i - Time.now.to_i) < INVOICE_GRACE_PERIOD.to_i)
  end

  def cancel_banner_content
    total_seconds = (Time.parse(current_account.get_account_cancel_revertible_key['time_of_auto_cancel']).utc - Time.zone.now.utc)
    I18n.t('account_canceled_banner', time_remaining: formatted_time_diff(total_seconds))
  end

  def downgrade_request_banner_content(type = 'downgrade') # type can be "downgrade" or "cancellation"
    next_renewal_at = current_account.subscription_from_cache.next_renewal_at
    formated_dt = formated_date(next_renewal_at, {format:  :short_day_separated, include_year: true})
    total_seconds = (next_renewal_at - Time.zone.now)
    time_remaining_in_words = timediff_in_words(total_seconds)
    subscription_url = current_account.subscription_url
    cancellation_date = current_account.cancellation_date
    cancellation_dt = formated_date(cancellation_date, {format:  :short_day_separated, include_year: true})
    next_update_at = (type == 'cancellation') ? cancellation_dt : formated_dt
    content = I18n.t("accounts.cancel.cancel_request_modal.#{type}_request_banner",  next_renewal_at: next_update_at, time_remaining: time_remaining_in_words )
    plan_change_dump = current_account.plan_change_dump
    mismatches = current_account.downgrade_count_mismatch(plan_change_dump)
    content = itsm_downgrade_request_banner_content(content, mismatches)
    content += (" " + I18n.t("accounts.cancel.cancel_request_modal.view_more",  link: (%w(downgrade subscription_changes).include?(type) ? subscription_url : "/account#other-details") ) + "<br/>")
    return content
  end

  def itsm_downgrade_request_banner_content(content, mismatches)
    if mismatches.present?
      count_mismatch = current_account.esm_cloud_type? ? "downgrade_count_mismatch_esm" : current_account.subscription.core? ? 'downgrade_count_mismatch_msp' : "downgrade_count_mismatch"
      content += (" " + I18n.t("js_translations.downgrade_policy.#{count_mismatch}"))
    end
    content + (" " + I18n.t('js_translations.downgrade_policy.plan_downgrade_with_business_agents')) if current_account.downgrade_with_business_agent_addon?
    content
  end

  def invoice_due_date
    account_additional_settings[:invoice_due_date]
  end

  def grace_period_exceeded?
    #Existing settings don't have invoice_due_date. So returning true as default
    return true if online_customer?
    return true unless invoice_due_date
    (Time.now.utc.to_i - invoice_due_date > INVOICE_GRACE_PERIOD)
  end

  def account_additional_settings
    current_account.account_additional_settings_from_cache.additional_settings
  end

  def active?
    current_account.subscription_from_cache.active?
  end

  def online_customer?
    account_additional_settings[:auto_collection] == Billing::Constants::ONLINE
  end
  end
end
