# frozen_string_literal: true
module Billing::Constants

  EVENTS = %w(subscription_changed subscription_activated subscription_renewed
            subscription_cancelled subscription_reactivated card_added
            card_updated payment_succeeded payment_refunded card_deleted
            invoice_generated invoice_updated invoice_deleted subscription_scheduled_cancellation_removed subscription_renewal_reminder customer_changed subscription_shipping_address_updated)

  # Events to be synced for all sources including API.
  SYNC_EVENTS_ALL_SOURCE = %w(payment_succeeded payment_refunded subscription_reactivated)

  INVOICE_EVENTS = %w(invoice_generated invoice_updated invoice_deleted)

  ADDITIONAL_INVOICE_EVENTS = %w(payment_succeeded subscription_cancelled)

  ALL_INVOICE_EVENTS = INVOICE_EVENTS + ADDITIONAL_INVOICE_EVENTS

  REMIND_BEFORE = 3.hours

  INVOICE_TYPES = {
      recurring: "0",
      non_recurring: "1"
  }

  EVENT_SOURCES = {
      api: "api",
      hosted_page: "hosted_page"
  }

  META_INFO = {:plan => :subscription_plan_id, :renewal_period => :renewal_period,
               :agents => :agent_limit, :free_agents => :free_agents, :assets => :asset_limit,
               :free_assets => :free_assets}

  ADDRESS_INFO = {:first_name => :first_name, :last_name => :last_name, :address1 => :billing_addr1,
                  :address2 => :billing_addr2, :city => :billing_city, :state => :billing_state,
                  :country => :billing_country, :zip => :billing_zip}

  IN_TRIAL = "in_trial"
  CANCELLED = "cancelled"
  NO_CARD = "no_card"
  OFFLINE = "off"
  PAID = "paid"
  VOIDED = 'voided'
  PAYMENT_DUE = 'payment_due'
  NON_RENEWING = 'non_renewing'
  TRIAL = "trial"
  FREE = "free"
  ACTIVE = "active"
  SUSPENDED = "suspended"
  ONLINE = 'on'
  BILLING_SITE = 'freshworks'

  TRUE = "true"

  ONLINE_EMAIL = 'billing@freshworks.com'
  OFFLINE_EMAIL = 'receivables@freshworks.com'

  CB_SS_CURRENCY_MAPPING = {}.tap do |result|
    result[1] = :freshservice
    result[2] = :freshservice_eur
    result[3] = :freshservice_inr
    result[4] = :freshservice_aud
    result[5] = :freshservice_gbp
    result[6] = :freshservice_brl
    result[7] = :freshservice_zar
  end

  DEFAULT_TRIAL_DAYS = 14

  SERVICE_DESK_ACCOUNT = 'Service Desk Mode'.freeze
  ALLOWED_SUBSCRIPTION_PLANS = %w[Pro Enterprise]
  MAX_DAY_PASSES = 500
end
