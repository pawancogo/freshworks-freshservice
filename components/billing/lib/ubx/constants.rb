# frozen_string_literal: true
module Ubx
  module Constants
    INT_STACK = 'features'
    INT_ROUTING_KEY = 'subscription_create_INT'
    VA_SESSION_INT_ROUTING = 'va_bot_session_INT'
    EVENT_SUBSCRIPTION_CREATE = 'CREATE_SUBSCRIPTION'
    TRIAL_AGENT_COUNT_2023 = 10
    VENDOR_NAME = 'chargebee'
    DEFAULT_ITIM_PLAN = 'Enterprise'
    ENDPOINTS = {
      subscriptions: '/subscriptions',
      subscription: '/subscriptions/%{ubx_subscription_id}',
      cancel_subscription: '/subscriptions/%{ubx_subscription_id}/cancel',
      remove_scheduled_changes: '/subscriptions/%{ubx_subscription_id}/remove_scheduled_changes',
      remove_scheduled_cancellation: '/subscriptions/%{ubx_subscription_id}/remove_scheduled_cancellation',
      reactivate_subscription: '/subscriptions/%{ubx_subscription_id}/reactivate',
      renewal_estimate: '/subscriptions/%{ubx_subscription_id}/renewal_estimate',
      invoices_charge_addon: '/invoices/charge_addon',
      subscription_change_term_end: '/subscriptions/%{ubx_subscription_id}/change-term-end',
      retrieve_with_scheduled_changes: '/subscriptions/%{ubx_subscription_id}/retrieve_with_scheduled_changes',
      customer_data: '/billing-customers/%{customer_id}',
      addons: '/addons',
      update_bundle: '/subscriptions/%{ubx_subscription_id}/bundle',
      switch_currency: '/subscriptions/%{ubx_subscription_id}/switch_currency',
      vendor_id: '/subscriptions/%{ubx_subscription_id}/vendor-id'
    }
    ADDONS_HANDLER = {
      addition: { saas_management: Billing::Handler::Addons::SaasManagement,
                  freddy_copilot: Billing::Handler::Addons::FreddyCopilot
      },
      addition_or_removal: {},
      removal: { business_agents: Billing::Handler::Addons::BusinessAgent },
      any: {
        connector_app_tasks: Billing::Handler::Addons::IntegrationCenter,
        sandbox: Billing::Handler::Addons::Sandbox ,
        esignature: Billing::Handler::Addons::Esignature,
        api_pack_v3: Billing::Handler::Addons::ApiPackV3,
        freshservice_it_infra_mgmt_enterprise: Billing::Handler::Addons::Fsitim,
        freshservice_it_infra_mgmt_pro: Billing::Handler::Addons::Fsitim,
        freshservice_it_infra_mgmt_growth: Billing::Handler::Addons::Fsitim
      }
    }
    EVENT_ADDON_HANDLER_MAP = {}.tap do |result|
      Billing::Handler::Addons.constants.select do |handler_class_name|
        handler_class = Billing::Handler::Addons.const_get(handler_class_name)
        next unless handler_class.respond_to?(:callback_events)
        handler_class.callback_events.each do |event|
          result[event] ||= {}
          result[event][handler_class.addon_name] = handler_class
        end
      end
    end
    ENTITIES_HANDLER = {
      assets: Billing::Handler::Entities::Asset,
      requester_pm_licenses: Billing::Handler::Entities::FrProject,
      agents: Billing::Handler::Entities::AgentQuantity,
      business_agents: Billing::Handler::Entities::BusinessAgent,
      copilot: Billing::Handler::Entities::Copilot,
      sandbox: Billing::Handler::Entities::Sandbox,
      fsitim: Billing::Handler::Entities::Fsitim
    }
    BACKWARD_ENTITIES_HANDLER = {
      plan_change: Billing::Handler::Entities::PlanChange
    }
    SUBSCRIPTION_CONFIG_ATTRS = {
      subscription_plan_id: 'SubscriptionPlan',
      billing_cycle: 'SubscriptionPlan',
      agent_limit: 'AgentQuantity',
      asset_size: 'Asset',
      requester_pm_total_licenses: 'FrProject',
      business_agents: 'BusinessAgent',
      copilot: 'Copilot',
      sandbox: 'Sandbox',
      fsitim: 'Fsitim'
    }
    NEW_ADDONS_REGEX = "freshservice"

    ADDON_ID_REGEX = 'freshservice'
    FSITIM_ADDON_ID_REGEX = 'fsitim'
    GRANDFATHERING_ADDON_REGEX = 'grandfathering'
    INSIGHTS_ADDON_REGEX = 'freddy_insights'
    COPILOT_ADDON_REGEX = "freddy_copilot"
    FSITIM_PREFIXADDON_REGEX = "freshservice_it_infra_mgmt"
    ADDON_PLANS = %w(enterprise pro)
    ADDON_BILLING_CYCLE_YEARLY = 'yearly'

    NON_RECURRING_ADDONS = {
      connector_apps: 'freshservice_connector_app_tasks_auto_recharge'
    }

    FREE_ACCOUNTS_CONDITION = [" subscriptions.state IN ('free','active') and subscriptions.amount = 0 "].freeze
    TRIAL_ACCOUNTS_CONDITION = [" subscriptions.state = 'trial' "].freeze
    PAID_ACCOUNTS_CONDITION = [" subscriptions.state = 'active' and subscriptions.amount > 0 "].freeze

    SUBSCRIPTION_ADDON_MAPPING_COLUMNS = %w(id subscription_addon_id account_id subscription_id quantity)
    UBX_WHITELISTED_EVENTS = %w(CARD_ADDED CARD_DELETED CARD_UPDATED CUSTOMER_CHANGED INVOICE_DELETED INVOICE_GENERATED INVOICE_UPDATED
    PAYMENT_REFUNDED PAYMENT_SUCCEEDED SUBSCRIPTION_ACTIVATED SUBSCRIPTION_CANCELLATION_SCHEDULED SUBSCRIPTION_CANCELLED SUBSCRIPTION_CHANGED SUBSCRIPTION_CHANGES_SCHEDULED SUBSCRIPTION_CREATED
    SUBSCRIPTION_REACTIVATED SUBSCRIPTION_RENEWAL_REMINDER SUBSCRIPTION_RENEWED SUBSCRIPTION_SCHEDULED_CANCELLATION_REMOVED SUBSCRIPTION_SCHEDULED_CHANGES_REMOVED).freeze
    SUBSCRIPTION_CHANGES_SCHEDULED = 'SUBSCRIPTION_CHANGES_SCHEDULED'

    SUBSCRIPTION_CHANGES = 'subscription_changes'
    SUB_CHANGES_SCHEDULED = :sub_changes_scheduled
    SUB_CHANGES_SCHEDULED_REMOVED = :subscription_scheduled_changes_removed
    DOWNGRADE_REQUEST = :downgrade_request
    DOWNGRADE = 'downgrade'
    AUTHORIZED = 'authorized'
    UNAUTHORIZED = 'unauthorized'
    SUBSCRIPTION_CREATED = 'SUBSCRIPTION_CREATED'
    CUSTOMER_EVENTS = %w(customer_changed card_added card_updated card_deleted )
    SUBSCRIPTION_CANCELLATION = 'cancellation'
    UBX_VALIDATION = 'billing/ubx_validation'
    BILLING_EMAIL = 'subscription-default-email@freshservice.com'
    PRODUCT_NAME = %w(businessteam)
    HALFREARLYB_ILLING_PERIOD = %w(halfyearly half_yearly )
    FEATURE_ADDON_CBNAME = {
      orchestration: 'fs_orch_pack',
      connector_app: 'freshservice_connector_app_tasks_auto_recharge',
      core: 'core'
    }
    MIGRATION_STATUS = 'Completed'
    ASSET_PACK_SIZES = {
      "500_pack": 500,
      "unlimited": 20000,
      "max": 500000,
      'fsitim': 500
    }
    SUBSCRIPTION_CREATE_FAILURE_ATTRIBUTES = %w(customer[first_name] customer[last_name] customer[company] customer[email])
    CUSTOMER_INFO_MAX_LENGTH = 70
    BUSINESS_AGENT = :business_agents
    AGENT_TYPE = { agent: "agents", it_agent: "it_agents", business_agent: "business_agents"}

    # skipping only FS client and Marketplace Client now.
    SKIPPED_FS_SUBSCRIPTION_VALIDATION_CLIENTS = [FRESHID_V2_CLIENT_ID, MarketplaceConfig::CLIENT_ID_FRESHID_V2]
    CLOUD_TYPES = {
      itsm: %w(starter growth pro enterprise),
      esm: %w(businessteampro),
      msps: %w(core)
    }.deep_freeze
    ITSM = "ITSM"
    ESM = "ESM"
    ITIM = "d42"
    FRESHSERVICE = "freshservice"
    AGENT_CONVERSION_PRIVILEGES = [:admin_tasks, :manage_agents, :manage_contacts, :delete_contact, :assume_contact_identity, :manage_department, :delete_department, :manage_all_projects, :analytics_view_orchestration, :view_itil_advanced_reports].freeze
    COPILOT_MIGRATION_ADDON_CUT_OFF_DATE = "11/10/2023"
    ADMIN_CONSOLE = 'admin_console'
  end
end
