# frozen_string_literal: true
module Billing
  module Handler
    module Entities
      class PlanChange
        attr_reader :params

        def initialize(params:, existing_addons: [], options: {})
          @params = params
          @subscription = Account.current.subscription_from_cache
          @subscription_attributes = {}
        end

        def perform
          plan_change_response
        end

        def cloud_change_helper
          @cloud_change_helper ||= Billing::Helper::CloudTypeChangeHelper.new(@subscription, params[:plan_id])
        end

        def populate_errors
          I18n.t('activerecord.errors.ubx.invalid_msps_plan_change') if cloud_change_helper.msp_cloud_type_change?
          I18n.t('activerecord.errors.ubx.invalid_essentials_plan_change') if cloud_change_helper.itsm_to_esm? || cloud_change_helper.esm_to_itsm?
        end

        def core_plan?
          @subscription.core? || params[:plan_id].include?('core')
        end

        def plan_change_response
          {
            result: core_plan? ? !cloud_change_helper.msp_cloud_type_change? : !cloud_change_helper.itsm_to_esm? && !cloud_change_helper.esm_to_itsm?,
            resync: core_plan? ? cloud_change_helper.msp_cloud_type_change? : cloud_change_helper.itsm_to_esm? || cloud_change_helper.esm_to_itsm?
          }
        end
      end
    end
  end
end
