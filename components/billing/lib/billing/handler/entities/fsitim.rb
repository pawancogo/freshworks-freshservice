# frozen_string_literal: true
module Billing::Handler::Entities
  class Fsitim
    attr_reader :params, :subscription, :db_assets

    def initialize(params:, existing_addons: [], options: {})
      @params = params
      @subscription = Account.current.subscription_from_cache
      @old_subscription = options[:old_subscription]
      @resync = false
      @fsitim_addons = []
      @existing_addons = existing_addons
    end

    def perform
      return response if non_itim_plan? || !Account.current.fsitim_addon_enabled?
      @existing_addons.reject! { |f| f[:id] == self.class.fsitim_asset_addon_id(params[:addons]) }
      check_asset_mismatch
      response
    end

    def populate_errors
      I18n.t('activerecord.errors.ubx.entities_count',  count: db_assets, entity: I18n.t('js_translations.downgrade_policy.assets') )
    end

    class << self
      def downgrade?(config_hash, subscription)
        total_au_purchased, new_total_au_purchased = ((fsitim_usage_details[:total_itim_count_including_free_and_paid].to_i - fsitim_usage_details[:free_itim_provided].to_i).to_i / 500) , config_hash[:fsitim]
        new_total_au_purchased < total_au_purchased
      end

      def fsitim(subscription_changes)
        fsitim_addon = fetch_fsitim_addons(subscription_changes.dig(:addons))
        calc_cb_fsitim_addon_count(fsitim_addon)
      end

      def fsitim_asset_addon_id(addons)
        addon = fetch_fsitim_addons(addons).first
        return addon[:id] if addon.present?
        #When there is usage in D42 and addon is removed in CB using this we will readd the d42 addon
        plan_name = fsitim_usage_details[:plan_name] || Ubx::Constants::DEFAULT_ITIM_PLAN
        currency_name = Account.current.currency_name.downcase
        current_subscription.fsitim_addon_id(plan_name, currency_name, renewal_period)
      end

      def fetch_fsitim_addons(addons)
        (addons || []).each_with_object([]) do |addon, result|
          if addon[:id].match?(/fsitim_/)
            result << {}.tap do |f|
              f[:id] = addon[:id]
              f[:quantity] = addon[:quantity]
              f[:unit_price] = addon[:unit_price]  if addon[:unit_price]
            end
          end
        end
      end

      def calc_cb_fsitim_addon_count(asset_addons)
        asset_addons.each_with_object({ sum: 0 }) do |addon, result|
          result[:sum] += addon[:quantity]
        end[:sum]
      end

      def renewal_period
        current_subscription.renewal_period == 6 ? Ubx::Constants::HALFREARLYB_ILLING_PERIOD[0]  : ::SubscriptionPlan.billing_cycle_by_id[current_subscription.renewal_period]
      end

      def fsitim_usage_details
         begin
           Billing::Service::ItimService.fetch_itim_usage_details
         rescue => e
           Rails.logger.error "Exception occurred in retrieve_addons::#{Account.current.id}\n#{e.message}"
         end
      end

      def current_subscription
        Account.current.subscription
      end
    end

    private

    def check_asset_mismatch
      if required_itim_packs > cb_asset_count
        @resync = true
        @fsitim_addons = corrected_asset_pack
      else
        @fsitim_addons = cb_fsitim_addon
      end
    end


    def required_itim_packs
      @au_packs ||= self.class.fsitim_usage_details[:itim_packs_required].to_i
    end

    def corrected_asset_pack
      @correct_asset_pack ||= [
        {}.tap do |addon|
          addon[:quantity] = required_itim_packs
          addon[:id] = self.class.fsitim_asset_addon_id(cb_fsitim_addon)
          cb_fsitim_addon.each do |f|
            addon[:unit_price] = f[:unit_price] if f[:id] == addon[:id] && f[:unit_price]
          end
        end
      ]
    end

    def cb_fsitim_addon
      @cb_asset_addons ||= self.class.fetch_fsitim_addons(params[:addons])
    end

    def cb_asset_count
      @cb_asset_count ||= self.class.calc_cb_fsitim_addon_count(cb_fsitim_addon)
    end

    def db_assets
      @db_assets ||= self.class.fsitim_usage_details[:total_itim_consumed].to_i
    end

    def non_itim_plan?
      ::SubscriptionPlan::NON_ASSET_PLANS[plan_id]
    end

    def plan_id
      @plan_id ||= ::SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[::Billing::Subscription.helpkit_plan[params[:plan_id]].to_sym]
    end

    def response
      {}.tap do |result|
        result[:result] = @fsitim_addons
        result[:resync] = @resync
      end
    end
  end
end