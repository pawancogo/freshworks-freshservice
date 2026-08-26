# frozen_string_literal: true

module Interstellar
  class PayloadBuilder
    attr_reader :payload_type

    CRM_STATES = { 'active' => 'Customer', 'suspended' => 'Trial Expired', 'trial' => 'Trial', 'free' => 'Free' }.freeze

    LEAD_INFO = {
      default: {
        emails: :admin_email
      },
      custom: {
        cf_cf_fserviceaccountid: :id, cf_cf_fserviceaccounturl: :full_domain
      }
    }.freeze

    SIGN_UP_INFO = {
      default: {
      },
      custom: {
        cf_fserviceotherreferrer: :other_referrer, cf_cf_fservicesignupreferrer: :landing_url,
        cf_cf_fservicelastreferrer: :referrer
      }
    }.freeze

    SUBSCRIPTION_INFO = {
      custom: {
        cf_cf_fserviceplan: :plan_name, cf_cf_fservicemrr: :cmrr, cf_cf_fserviceagentcount: :agent_limit,
        cf_cf_fservicecustomerstatus: :state, cf_cf_fservicerenewalperiod: :renewal_period
      }
    }.freeze

    def initialize(payload_type)
      @payload_type = payload_type
    end

    def build_payload(options = {})
      options.present? ? send("#{@payload_type}_payload", options) : send("#{@payload_type}_payload")
    end

    private

    def new_signup_payload
      account_info = user_info
      sub_info = subscription_info
      misc = conversion_metric ? sign_up_info : {default: {unique_identifier: {}}, contact: {custom_field: {}}}
      lead_details = { unique_identifier: {}, contact: {} }
      lead_details[:unique_identifier] = account_info[:default][:unique_identifier].merge(misc[:default][:unique_identifier])
      lead_details[:contact][:custom_field] = account_info[:contact][:custom_field].merge(sub_info[:contact][:custom_field]).merge(misc[:contact][:custom_field])
      lead_details
    end

    def subscription_updated_payload
      contact_data = subscription_info
      contact_data.merge({unique_identifier: {emails: admin_email}})
    end

    def account_deleted_payload
      contact_data = {contact: {custom_field: {cf_cf_fservicecustomerstatus: 'Deleted'}}}
      contact_data.merge({unique_identifier: {emails: admin_email}})
    end

    def account_activated_payload
      contact_data = {contact: {custom_field: {cf_cf_fserviceactivated: true}}}
      contact_data.merge({unique_identifier: {emails: admin_email}})
    end

    def high_intent_activity_payload
      { unique_identifier: {emails: admin_email}, contact: {custom_field: {cf_exintentscore: 'High'}} }
    end

    def user_info
      {
        default: { unique_identifier: LEAD_INFO[:default].each_with_object({}) { |(k, v), h| h[k] = account.send(v);  } },
        contact: { custom_field: LEAD_INFO[:custom].each_with_object({}) { |(k, v), h| h[k] = account.send(v); } }
      }
    end

    def subscription_info
      {
        contact:
          {
            custom_field: SUBSCRIPTION_INFO[:custom].each_with_object({}) { |(k, v), h| h[k] = CRM_STATES[subscription.send(v).to_s] || subscription.send(v).to_s; }.merge(
              cf_cf_fservicesignupdate: subscription.created_at.strftime('%Y-%m-%d'),
              cf_cf_fservicerenewaldate: subscription.next_renewal_at.strftime('%Y-%m-%d'),
              cf_fservice_billing_url: account.manage_subscription_url
            )
          }
      }
    end

    def update_lead_payload(options)
      answers = options
      event_payload = WorkspaceStrategies::Helpers::AccountOnboarding.fetch('onboarding_questionnaire_event_payload', answers: answers)
      return if event_payload.nil?
      event_payload[:event]
    end

    def sign_up_info
      {
        default: { unique_identifier: SIGN_UP_INFO[:default].each_with_object({}) { |(k, v), h| h[k] = conversion_metric.send(v).to_s; } },
        contact: { custom_field: SIGN_UP_INFO[:custom].each_with_object({}) { |(k, v), h| h[k] = conversion_metric.send(v).to_s; } }
      }
    end

    def account
      @account ||= Account.current
    end

    def subscription
      @subscription ||= Account.current.subscription_from_cache
    end

    def admin_email
      @admin_email ||= account.admin_email
    end

    def conversion_metric
      @conversion_metric ||= account.conversion_metric
    end
  end
end
