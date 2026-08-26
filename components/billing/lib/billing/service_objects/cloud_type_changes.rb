# frozen_string_literal: true
module Billing
  module ServiceObjects
    class CloudTypeChanges
      attr_reader :params
      def initialize(params)
        @params = params
      end

      def valid?
        false
      end

      def success_response
        hash_dump = cloud_change_helper.hash_dump
        hash_dump.merge({addons: params_addons})
      end

      def error_response
        {
          error: {
            message: params_plan_id ? I18n.t('activerecord.errors.ubx.invalid_plan_switch') : I18n.t('activerecord.errors.ubx.invalid_plan_switch_payload')
          }
        }
      end

      private

      def params_plan_id
        params&.dig(:new_subscription, :plan_id)
      end

      def params_addons
        params&.dig(:new_subscription, :addons) || []
      end

      def cloud_change_helper
        @cloud_change_helper ||= Billing::Helper::CloudTypeChangeHelper.new(Account.current.subscription, params_plan_id)
      end
    end
  end
end
