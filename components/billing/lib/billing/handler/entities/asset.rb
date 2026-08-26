# frozen_string_literal: true
module Billing::Handler::Entities
  class Asset
    attr_reader :params, :subscription, :db_assets

    def initialize(params:, existing_addons: [], options: {})
      @params = params
      @subscription = Account.current.subscription_from_cache
      @old_subscription = options[:old_subscription]
      @resync = false
      @asset_addons = []
      existing_addons.reject! { |f| %w[500_packet_v3 unlimited_packet_v3].include?(f[:id]) }
    end

    def perform
      return response if non_asset_plan? || ((!params[:addons] || cb_asset_addons.blank?) && db_assets <= free_assets)
      check_asset_mismatch
      response
    end

    def populate_errors
      I18n.t('activerecord.errors.ubx.entities_count',  count: db_assets, entity: I18n.t('js_translations.downgrade_policy.assets') )
    end

    class << self
      def downgrade?(config_hash, subscription)
        old_asset_size, new_asset_size = subscription.asset_size, config_hash[:asset_size]
        return false if old_asset_size == new_asset_size || new_asset_size.nil?
        old_asset_size.nil? && !new_asset_size.nil? || old_asset_size > new_asset_size
      end

      def asset_size(subscription_changes)
        asset_count = calc_cb_asset_count(fetch_asset_addons(subscription_changes.dig(:addons) || [])) + ::SubscriptionPlan::PLAN_FREE_ASSETS[subscription_changes.dig(:plan_id).split('_')[0].to_sym]
        (asset_count > Ubx::Constants::ASSET_PACK_SIZES[:max]) ? nil : asset_count # we use nil as unlimited in many places.
      end

      def fetch_asset_addons(addons)
        (addons || []).each_with_object([]) do |addon, result|
          if addon[:id].match?(/_packet_/)
            result << {}.tap do |f|
              f[:id] = addon[:id]
              f[:quantity] = addon[:quantity]
              f[:unit_price] = addon[:unit_price]  if addon[:unit_price]
            end
          end
        end
      end

      def calc_cb_asset_count(asset_addons)
        asset_addons.each_with_object({ sum: 0 }) do |addon, result|
          result[:sum] += addon[:id].match?('unlimited') ? (Ubx::Constants::ASSET_PACK_SIZES[:max] + 1) : addon[:id].split('_')[0].to_i * addon[:quantity]
        end[:sum]
      end
    end

    private

    def check_asset_mismatch
      if db_assets > (cb_asset_count + free_assets)
        @resync = true
        @asset_addons = corrected_asset_pack
      else
        @asset_addons = cb_asset_addons
      end
    end

    def corrected_asset_pack
      @correct_asset_pack ||= [
        {}.tap do |addon|
          addon[:id], addon[:quantity] = get_new_asset_pack(db_assets - free_assets)
          cb_asset_addons.each do |f|
            addon[:unit_price] = f[:unit_price] if f[:id] == addon[:id] && f[:unit_price]
          end
        end
      ]
    end

    def get_new_asset_pack(count)
      new_asset_addon_name = (count > Ubx::Constants::ASSET_PACK_SIZES[:unlimited]) ? 'unlimited_packet_v3' : '500_packet_v3'
      quantity = (count >= Ubx::Constants::ASSET_PACK_SIZES[:unlimited]) ? 1 : (count.to_f / Ubx::Constants::ASSET_PACK_SIZES[:"500_pack"]).ceil
      [new_asset_addon_name, quantity]
    end

    def cb_asset_addons
      @cb_asset_addons ||= self.class.fetch_asset_addons(params[:addons])
    end

    def cb_asset_count
      @cb_asset_count ||= self.class.calc_cb_asset_count(cb_asset_addons)
    end

    def free_assets
      ::SubscriptionPlan::PLAN_FREE_ASSETS[::SubscriptionPlan::SUBSCRIPTION_PLAN_IDS[plan_id].downcase.to_sym]
    end

    def db_assets
      @db_assets ||= subscription.total_assets(@old_subscription) || subscription.total_managed_assets
    end

    def non_asset_plan?
      ::SubscriptionPlan::NON_ASSET_PLANS[plan_id]
    end

    def plan_id
      @plan_id ||= ::SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[::Billing::Subscription.helpkit_plan[params[:plan_id]].to_sym]
    end

    def response
      {}.tap do |result|
        result[:result] = @asset_addons
        result[:resync] = @resync
        result[:asset_size] = Itil::AssetPlan.total_asset_size(@asset_addons)
      end
    end
  end
end
