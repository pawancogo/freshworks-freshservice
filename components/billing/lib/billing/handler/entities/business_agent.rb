# frozen_string_literal: true
module Billing::Handler::Entities
  class BusinessAgent
    attr_reader :params, :subscription, :cloud_change_helper

    def initialize(params:, existing_addons: [], options: {})
      @params = params
      @subscription = current_account.subscription_from_cache
      @resync = false
      @esm_addon = []
      existing_addons.reject! { |f| f[:id] == ::SubscriptionPlan::BUSINESS_AGENT_ADDON_ID }
      @cloud_change_helper = options[:cloud_change_helper] || {}
    end

    def perform
      if business_agent_plan? && eligible_for_esm_addon? && trial_not_present?
        check_mismatch
      else
        # { "plan_id": "growth_monthly", "plan_quantity": 4, "end_of_term": false" } or non-eligible plan
        (set_resync; set_error_msg(:invalid)) if cb_params_present?
      end
      response
    end

    def populate_errors
      @error_msg
    end

    class << self
      def downgrade?(config_hash, subscription)
        return false unless subscription.account.allowed_to_add_esm_addon?
        config_hash[:business_agents].to_i < Account.current.subscribed_business_agent_licenses
      end

      def business_agents(subscription_changes)
        fetch_esm_addon(subscription_changes.dig(:addons))&.dig(:quantity).to_i
      end

      def fetch_esm_addon(addons)
        addons&.detect {|addon| addon[:id] == ::SubscriptionPlan::BUSINESS_AGENT_ADDON_ID }
      end

      def eligible_for_trial_addon?
        Account.current.subscription_from_cache.active? && Account.current.subscribed_business_agent_licenses == 0 && Account.current.allowed_to_add_esm_addon?
      end
    end

    private

    def business_agent_plan?
      ::SubscriptionPlan::BUSINESS_AGENT_ADDON_PLANS[plan_id]
    end

    def plan_id
      ::SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[::Billing::Subscription.helpkit_plan[params[:plan_id]].to_sym]
    end

    def cb_params_present?
      params[:addons] && cb_esm_addon.present?
    end

    def check_mismatch
      if valid_cloud_change?
        populate_addon_response(addons: corrected_esm_addon(cloud_change_ba_addon_count))
      elsif cb_params_present? # { "plan_id": "enterprise_monthly", plan_quantity": 4, "addons": [{"id": "business_agents","quantity": 5,"unit_price": 3900}], "end_of_term": false}
        if db_business_agents_count_higher?
          set_resync_and_populate_crct_esm_addons
          set_error_msg(:reducing_addon_count)
        else
          populate_addon_response
        end
      elsif db_business_agents_count > 0 # { "plan_id": "enterprise_monthly", "plan_quantity": 4, "end_of_term": false }
        set_resync_and_populate_crct_esm_addons
        set_error_msg(:removing_addon)
      end
    end

    def set_resync_and_populate_crct_esm_addons
        set_resync
        populate_addon_response(addons: corrected_esm_addon)
    end

    def set_resync
      @resync = true
    end

    def populate_addon_response(addons: cb_esm_addon_array)
      @esm_addon = addons
    end

    def corrected_esm_addon(business_agent_count = db_business_agents_count)
      [
        {}.tap do |addon|
          addon[:id] = ::SubscriptionPlan::BUSINESS_AGENT_ADDON_ID
          addon[:quantity] = business_agent_count
          addon[:unit_price] = cb_esm_addon[:unit_price] if cb_esm_addon && cb_esm_addon[:unit_price]
        end
      ]
    end

    def cloud_change_ba_addon_count
      if cb_params_present?
        if cloud_change_helper[:business_agents] > cb_esm_addon[:quantity]
          set_resync
          set_error_msg(:reducing_addon_count)
          cloud_change_helper[:business_agents]
        else
          cb_esm_addon[:quantity]
        end
      else
        set_resync
        set_error_msg(:removing_addon)
        cloud_change_helper[:business_agents]
      end
    end

    def db_business_agents_count
      @db_business_agents_count ||= current_account.business_agent_count
    end

    def db_business_agents_count_higher?
      db_business_agents_count > cb_esm_addon_count
    end

    def cb_esm_addon_count
      @cb_esm_addon_count ||= cb_esm_addon[:quantity].to_i
    end

    def cb_esm_addon
      @cb_addon ||= self.class.fetch_esm_addon(params[:addons])
    end

    def cb_esm_addon_array
      cb_esm_addon ? [cb_esm_addon] : []
    end

    def set_error_msg(key)
      @error_msg = case key
      when :invalid
        I18n.t('activerecord.errors.ubx.business_agent_invalid_plan')
      when :reducing_addon_count
        I18n.t('activerecord.errors.ubx.reduce_business_agent_addon_quantity', count: db_business_agents_count)
      when :removing_addon
        I18n.t('activerecord.errors.ubx.remove_business_agent_addon', count: db_business_agents_count)
      end
    end

    def response
      {
        result: @esm_addon ||[],
        resync: @resync
      }
    end

    def eligible_for_esm_addon?
      !current_account.msp_account?
    end

    def valid_cloud_change?
      defined?(@valid_cloud_change) ? @valid_cloud_change : @valid_cloud_change = false # cloud_change_helper[:esm_to_itsm] && cloud_change_helper[:business_agents] > 0
    end

    def trial_not_present?
      !(current_account.business_agent_addon_trial_feature_enabled? && !cb_params_present? && current_account.addon_trial_enabled?(::SubscriptionPlan::BUSINESS_AGENT_ADDON_ID))
    end

    def current_account
      Account.current
    end
  end
end
