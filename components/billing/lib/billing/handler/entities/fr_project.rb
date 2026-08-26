# frozen_string_literal: true
module Billing::Handler::Entities
  class FrProject
    attr_reader :params, :subscription, :db_requester_pm_licenses

    def initialize(params:, existing_addons: [], options: {})
      @params = params
      @subscription = Account.current.subscription_from_cache
      @resync = false
      @fr_addon = []
      existing_addons.reject! { |f| f[:id] == ::SubscriptionPlan::FR_PROJECT_ADDON_INFO[:addon_id] }
    end

    def perform
      return response unless (fr_project_plan? && subscription.account.features_included?(:fr_project)) && !(!params[:addons] && db_requester_pm_licenses == 0)
      check_mismatch
      response
    end

    def populate_errors
      I18n.t('activerecord.errors.ubx.entities_count',  count: db_requester_pm_licenses, entity: I18n.t('js_translations.downgrade_policy.requester_pm_licenses') )
    end

    class << self
      def downgrade?(config_hash, subscription)
        return false unless subscription.fr_project_plan?
        config_hash[:requester_pm_total_licenses].to_i < subscription.requester_pm_total_licenses.to_i
      end

      def requester_pm_total_licenses(subscription_changes)
        calc_cb_fr_count(fetch_fr_addon(subscription_changes.dig(:addons) || []))
      end

      def calc_cb_fr_count(fr_addon)
        fr_addon.each_with_object({ sum: 0 }) do |addon, result|
          result[:sum] += addon[:quantity]
        end[:sum]
      end

      def fetch_fr_addon(addons)
        (addons || []).each_with_object([]) do |addon, result|
          if addon[:id] == ::SubscriptionPlan::FR_PROJECT_ADDON_INFO[:addon_id]
            result << {}.tap do |f|
              f[:id] = addon[:id]
              f[:quantity] = addon[:quantity]
              f[:unit_price] = addon[:unit_price]  if addon[:unit_price]
            end
          end
        end
      end
    end

    private

    def fr_project_plan?
      ::SubscriptionPlan::FR_PROJECT_PLANS[plan_id]
    end

    def plan_id
      ::SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[::Billing::Subscription.helpkit_plan[params[:plan_id]].to_sym]
    end

    def check_mismatch
      if db_requester_pm_licenses > cb_fr_count
        @resync = true
        @fr_addon = corrected_fr_addon
      else
        @fr_addon = cb_fr_addon
      end
    end

    def corrected_fr_addon
      [
        {}.tap do |addon|
          addon[:id] = ::SubscriptionPlan::FR_PROJECT_ADDON_INFO[:addon_id]
          addon[:quantity] = db_requester_pm_licenses
          cb_fr_addon.each { |f| addon[:unit_price] = f[:unit_price] if f[:id] == addon[:id] && f[:unit_price] }
        end
      ]
    end

    def db_requester_pm_licenses
      @db_requester_pm_licenses ||= subscription.issued_requester_pm_licenses
    end

    def cb_fr_count
      @cb_fr_count ||= self.class.calc_cb_fr_count(cb_fr_addon)
    end

    def cb_fr_addon
      @cb_fr_addon ||= self.class.fetch_fr_addon(params[:addons])
    end

    def response
      { result: @fr_addon,
        resync: @resync
      }
    end
  end
end
