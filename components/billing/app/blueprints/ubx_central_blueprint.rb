# frozen_string_literal: true
class UbxCentralBlueprint < ApplicationBlueprint
  view :central_skeleton do

    field(:organisation_id) { |obj, _options| organisation_id(obj) }

    field :payload do |obj, options|
      payload = {
        event_type: Ubx::Constants::EVENT_SUBSCRIPTION_CREATE,
        vendor_name: Ubx::Constants::VENDOR_NAME,
        organisation_id: organisation_id(obj),
        token: token(obj),
        uuid: SecureRandom.uuid,
        'x-access-key': currency_access_key(obj),
        event_payload: {
          meta_data: meta_data(obj),
          plan_id: plan_id(obj),
          trial_end: trial_days,
          plan_quantity: plan_quantity(obj),
          'customer[first_name]': options.dig(:misc, :first_name) || obj.admin_first_name,
          'customer[last_name]': options.dig(:misc, :last_name) || obj.admin_last_name,
          'customer[company]': options.dig(:misc, :company_name) || obj.name,
          'customer[email]': options.dig(:misc, :email) || obj.invoice_emails.first
        }
      }
      payload[:event_payload][:misc] = ubx_meta_data(obj, options)
      payload
    end

    field(:region) { |_obj, _options| PodConfig['CURRENT_REGION'] }

    field :routing_key, if: ->(_field_name, _item, _options) { Rails.env.staging? } do
      routing_key
    end
  end

  private

  def self.routing_key
    Billing::UBX_CONFIG['int_stack'] ? Ubx::Constants::INT_ROUTING_KEY : nil
  end

  def self.organisation_id(account)
    account.organisation.org_uid
  end

  def self.freshid_account_id(account)
    account.freshid_account_id
  end

  def self.chargbee_old_version_plan_id(account)
    %{#{account.subscription_from_cache.subscription_plan.canon_name}_#{Billing::Subscription::BILLING_PERIOD[account.subscription_from_cache.renewal_period]}}
  end

  def self.chargbee_new_version_plan_id(account)
    %{#{product_id(account)}_#{SubscriptionPlan::SUBSCRIPTION_PLAN_NAME_BY_ID[account.subscription_from_cache.subscription_plan_id].downcase}_#{account.subscription_from_cache.currency_name.downcase}_#{Billing::Subscription::BILLING_PERIOD[account.subscription_from_cache.renewal_period].split('_').join('')}}
  end

  def self.product_id(account)
    SubscriptionPlan::SUBSCRIPTION_PLANS_PRODUCT_BY_ID[account.subscription_from_cache.subscription_plan_id]
  end

  def self.plan_id(account)
    product_id(account) ? chargbee_new_version_plan_id(account) : chargbee_old_version_plan_id(account)
  end

  def self.plan_quantity(account)
    account.subscription_from_cache.agent_limit ? account.subscription_from_cache.agent_limit : Ubx::Constants::TRIAL_AGENT_COUNT_2023
  end

  def self.meta_data(account)
    {}.tap do |meta_data|
      meta_data[:product_id] = FRESH_ID_V2_CONFIG[:product_id]
      meta_data[:account_id] = freshid_account_id(account).to_s
      meta_data[:external_id] = account.id.to_s
      meta_data[:bundle_name] = 'freshservice'
      meta_data[:customer_key] = "fservice.#{account.id}"
      meta_data[:domain] = account.full_domain if Rails.env.staging?
    end
  end

  def self.ubx_meta_data(obj, options)
    {}.tap do |misc|
      misc[:ubx_pc_version] = options[:misc][:ubx_pc_version] || '' if options[:misc].present?
      misc[:itam] = obj.itam_powered_from_device42? ? itim_meta_data : native_itam_meta_data
    end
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

  def self.token(account)
    Freshid::V2::Auth.refresh_client_access_token(account.organisation_domain).try(:credentials)&.access_token
  end

  def self.currency_access_key(account)
    product_id(account) ? Billing::UBX_CONFIG['unified_billing']['access_token'] : Billing::UBX_CONFIG['access_token'][currency_id(account)]
  end

  def self.currency_id(account)
    return account.subscription_from_cache.subscription_currency_id unless (country = account.conversion_metric&.country) && Subscription::Currencies::Constants::COUNTRY_MAPPING[country.upcase]
    Subscription::Currencies::Constants::CURRENCY_ID_MAPPING[Subscription::Currencies::Constants::COUNTRY_MAPPING[country.upcase].to_sym]
  end

  def self.trial_days
    Subscription.product_trial_days
  end
end
