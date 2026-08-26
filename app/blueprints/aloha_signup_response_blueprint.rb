# frozen_string_literal: true

# JSON for successful Aloha signup (`AlohaSignupController#create`).
class AlohaSignupResponseBlueprint < ApplicationBlueprint
  view :signup_success do
    field :redirect_url do |_account, options|
      options[:redirect_url]
    end
    field :account do |account, options|
      {
        id: account.id,
        domain: account.full_domain,
        name: account.name,
        type: (account.mode === 'msp') ? 'MSP' : 'ITSM',
        locale: options[:locale],
        timezone: account.time_zone,
        account_extensions: {
          subscription_state: account.subscription_from_cache.state,
          subscription_plan_id: account.subscription_from_cache.subscription_plan_id,
          external_domain: account.full_domain,
          helpdesk_name: account.helpdesk_name,
          system_user_id: account.system_user_from_cache.id,
          date_format: account.account_additional_settings_from_cache&.date_format&.to_s,
          time_format: (account.account_additional_settings_from_cache&.additional_settings.try(:[], :time_format) || FsTimeFormat::TIME_FORMATS[:default]),
          itam_version: account.itam_powered_from_device42? ? AccountConstants::DEVICE42_ITAM_VERSION : AccountConstants::FRESHSERVICE_ITAM_VERSION
        }
      }.compact
    end
    field :misc do |account, options|
      base = normalize_request_misc(options[:misc])
      pid = plan_id(account)
      itam_meta = account.itam_powered_from_device42? ? itim_meta_data : native_itam_meta_data
      base.merge('plan_id' => pid, 'itam' => itam_meta).compact
    end

    field :callback_domain do |account, _options|
      account.full_domain
    end

    field :access_key do |account, _options|
      currency_access_key(account)
    end
  end

  private

  def self.currency_access_key(account)
    product_id(account) ? Billing::UBX_CONFIG['unified_billing']['access_token'] : Billing::UBX_CONFIG['access_token'][currency_id(account)]
  end

  def self.currency_id(account)
    return account.subscription_from_cache.subscription_currency_id unless (country = account.conversion_metric&.country) && Subscription::Currencies::Constants::COUNTRY_MAPPING[country.upcase]
    Subscription::Currencies::Constants::CURRENCY_ID_MAPPING[Subscription::Currencies::Constants::COUNTRY_MAPPING[country.upcase].to_sym]
  end

  def self.native_itam_meta_data
    {}.tap do |itam|
      itam[:provider] = Ubx::Constants::FRESHSERVICE
      itam[:visible_as_plan] = false
    end
  end

  def self.itim_meta_data
    {}.tap do |itam|
      itam[:provider] = Ubx::Constants::ITIM
      itam[:visible_as_plan] = true
    end
  end

  def self.normalize_request_misc(misc)
    return {} if misc.blank?
    misc.to_unsafe_h.deep_stringify_keys
  rescue StandardError
    {}
  end

  def self.cb_new_version_plan_id(account)
    %{#{product_id(account)}_#{SubscriptionPlan::SUBSCRIPTION_PLAN_NAME_BY_ID[account.subscription_from_cache.subscription_plan_id].downcase}_#{account.subscription_from_cache.currency_name.downcase}_#{Billing::Subscription::BILLING_PERIOD[account.subscription_from_cache.renewal_period].split('_').join('')}}
  end

  def self.cb_old_version_plan_id(account)
    %{#{account.subscription_from_cache.subscription_plan.canon_name}_#{Billing::Subscription::BILLING_PERIOD[account.subscription_from_cache.renewal_period]}}
  end

  def self.product_id(account)
    SubscriptionPlan::SUBSCRIPTION_PLANS_PRODUCT_BY_ID[account.subscription_from_cache.subscription_plan_id]
  end

  def self.plan_id(account)
    product_id(account) ? cb_new_version_plan_id(account) : cb_old_version_plan_id(account)
  end
end
