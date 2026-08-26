# frozen_string_literal: true
module Billing::Handler::Entities
  class Copilot
    attr_reader :params, :subscription, :db_copilot_licenses

    def initialize(params:, existing_addons: [], options: {})
      @params = params
      @subscription = Account.current.subscription_from_cache
      @resync = false
      @copilot_addon = []
      @existing_addons = existing_addons
    end

    def perform
      return response unless copilot_plan? && Account.current.features_included?(:freddy_copilot)
      @existing_addons.reject! { |f| f[:id] == copilot_addon_id }
      check_mismatch(subscription) unless cb_copilot_count.zero?
      response
    end

    def populate_errors
      I18n.t('activerecord.errors.ubx.entities_count',  count: db_copilot_licenses, entity: I18n.t('js_translations.downgrade_policy.copilot_licenses') )
    end

    class << self
      def downgrade?(config_hash, subscription)
        return false unless subscription.copilot_plan?
        config_hash[:copilot].to_i < Account.current.subscribed_freddy_addon_licenses(:freddy_copilot)
      end

      def copilot(subscription_changes)
        addons = subscription_changes.dig(:addons)
        copilot_addons = fetch_copilot_addon(addons, freddy_copilot_addon_id(addons))
        calc_cb_copilot_count(copilot_addons)
      end

      def calc_cb_copilot_count(copilot_addon)
        copilot_addon.each_with_object({ sum: 0 }) do |addon, result|
          result[:sum] += addon[:quantity]
        end[:sum]
      end

      def freddy_copilot_addon_id(addons)
        freddy_copilot_addon = addons&.select { |addon| addon[:id].include?('freddy_copilot') } &.first
        freddy_copilot_addon.symbolize_keys[:id] if freddy_copilot_addon.present?
      end

      def fetch_copilot_addon(addons, copilot_addon_id)
        (addons || []).each_with_object([]) do |addon, result|
          if addon[:id] == copilot_addon_id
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

    def copilot_plan?
      ::SubscriptionPlan::FREDDY_ADDON_PLANS[plan_id]
    end

    def plan_id
      ::SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[::Billing::Subscription.helpkit_plan[params[:plan_id]].to_sym]
    end

    def check_mismatch(subscription)
      if db_copilot_licenses > cb_copilot_count
        @resync = true
        @copilot_addon = corrected_copilot_addon
      else
        @copilot_addon = cb_copilot_addon
      end
    end

    def corrected_copilot_addon
      [
        {}.tap do |addon|
          addon[:id] = copilot_addon_id
          addon[:quantity] = db_copilot_licenses
          cb_copilot_addon.each { |f| addon[:unit_price] = f[:unit_price] if f[:id] == addon[:id] && f[:unit_price] }
        end
      ]
    end

    # This is temp fix, if account admin is the only agent has copilot license, we are skipping the validation and allow them copilot addon removal
    def db_copilot_licenses
      @db_copilot_licenses ||= begin
        count = Account.current.copilot_enabled_users.count
        redis_count = BaseRedis.get_key(Account.current.copilot_license_key).to_i
        if count != redis_count
          Rails.logger.tagged("COPILOT-REDIS-COUT-RESET-#{Account.current.id}") { Rails.logger.info("DB count: #{count}, Redis Count: #{redis_count}") }
          BaseRedis.set_key(Account.current.copilot_license_key, count)
        end
        count = 0 if count == 1 && Account.current.agents.count == 1 && Account.current.agents.first.user.is_account_admin?
        count
      end
    end

    def cb_copilot_count
      @cb_copilot_count ||= self.class.calc_cb_copilot_count(cb_copilot_addon)
    end

    def cb_copilot_addon
      @cb_copilot_addon ||= self.class.fetch_copilot_addon(params[:addons], copilot_addon_id)
    end

    def response
      { result: @copilot_addon,
        resync: @resync
      }
    end

    def copilot_addon_id
      @copilot_addon_id ||= begin
        addon_id = self.class.freddy_copilot_addon_id(params[:addons])
        subscription.freddy_addon_id(:copilot, get_currency(addon_id), get_renewal_period(addon_id))
      end
    end

    def get_currency(addon_id)
      addon_id.dup.split('_')[3] if addon_id.present?
    end

    def get_renewal_period(addon_id)
      if addon_id
        addon_id.include?(Ubx::Constants::ADDON_BILLING_CYCLE_YEARLY) ? Ubx::Constants::ADDON_BILLING_CYCLE_YEARLY : Billing::Subscription::BILLING_PERIOD[1]
      else
        (subscription.renewal_period == 12) ? Ubx::Constants::ADDON_BILLING_CYCLE_YEARLY : Billing::Subscription::BILLING_PERIOD[1]
      end
    end
  end
end
