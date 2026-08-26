# frozen_string_literal: true

module Billing
  module Handler
    module Entities
      class Sandbox
        attr_reader :params

        SANDBOX_ADDON_MAX_LIMIT = 2

        def initialize(params:, existing_addons: [], options: {})
          @params = params
          @subscription = Account.current.subscription_from_cache
          @resync = false
          @sandbox_addon = []
          @existing_addons = existing_addons
          @cloud_change_helper = options[:cloud_change_helper] || {}
        end

        def perform
          return response unless sandbox_plan? && sandbox_addon
          @existing_addons.reject! { |f| f[:id].match(/sandbox_/) }
          check_mismatch
          response
        end

        class << self
          def downgrade?(config_hash, subscription)
            sandbox_addon = Account.current.addons_from_cache[:sandbox]
            return false unless subscription.sandbox_plan? && sandbox_addon
            config_hash[:sandbox].to_i < sandbox_addon[:quantity].to_i
          end

          def sandbox(subscription_changes)
            addons = subscription_changes.dig(:addons)
            sandbox_addon_id = sandbox_addon_id(addons)
            sandbox_addons = fetch_sandbox_addon(addons, sandbox_addon_id)
            calc_cb_sandbox_count(sandbox_addons)
          end

          def calc_cb_sandbox_count(sandbox_addon)
            sandbox_addon.each_with_object({ sum: 0 }) do |addon, result|
              result[:sum] += addon[:quantity]
            end[:sum]
          end

          def sandbox_addon_id(addons)
            sandbox_addon = addons&.select { |addon| addon[:id].include?('sandbox_') } &.first
            sandbox_addon.symbolize_keys[:id] if sandbox_addon.present?
          end

          def fetch_sandbox_addon(addons, sandbox_addon_id)
            (addons || []).each_with_object([]) do |addon, result|
              if addon[:id] == sandbox_addon_id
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

        def sandbox_plan?
          ::SubscriptionPlan::SANDBOX_ADDON_PLANS[plan_id]
        end

        def plan_id
          ::SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[::Billing::Subscription.helpkit_plan[params[:plan_id]].to_sym]
        end

        def sandbox_addon
          (params[:addons] || []).detect { |f| f[:id].match?(/sandbox_/) }
        end

        def check_mismatch
          if sandbox_addon[:quantity].to_i > sandbox_addon_max_limit
            Rails.logger.info("sandbox_addon_max_limit mismatch: #{sandbox_addon[:quantity].to_i} > #{sandbox_addon_max_limit}")
            @resync = true
            sandbox_addon[:quantity] = sandbox_addon_max_limit
            @sandbox_addon << sandbox_addon
          else
            @sandbox_addon << sandbox_addon
          end
        end

        def sandbox_addon_max_limit
          Rails.logger.info("sandbox_addon_max_limit: #{@subscription.sandbox_addon_max_limit}")
          (@subscription.sandbox_addon_max_limit || SANDBOX_ADDON_MAX_LIMIT).to_i
        end

        def response
          {
            result: @sandbox_addon,
            resync: @resync
          }
        end
      end
    end
  end
end
