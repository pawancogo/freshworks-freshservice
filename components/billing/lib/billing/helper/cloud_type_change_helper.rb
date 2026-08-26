# frozen_string_literal: true
module Billing
  module Helper
    class CloudTypeChangeHelper
      include ::Ubx::Constants

      attr_reader :cb_plan_id, :old_subscription

      def initialize(old_subscription, cb_plan_id)
        cb_plan_id = SubscriptionPlan::SUBSCRIPTION_PLAN_NAME_BY_ID[cb_plan_id] if cb_plan_id.is_a? Integer
        @cb_plan_id = cb_plan_id
        @old_subscription = old_subscription.dup
      end

      def cloud_type_change? # abstract whether cloud type is getting changed
        defined?(@cloud_type_change) ? @cloud_type_change : @cloud_type_change = esm_to_itsm? || itsm_to_esm?
      end

      def msp_cloud_type_change? # abstract whether cloud type is getting changed
        defined?(@msp_cloud_type_change) ? @msp_cloud_type_change : @msp_cloud_type_change = msp_cloud_type_changed? || cloud_type_changed_to_msp?
      end

      def esm_to_itsm? # specific to esm to itsm cloud type changed
        defined?(@esm_to_itsm) ? @esm_to_itsm : @esm_to_itsm = db_essentials_plan? && cb_itsm_cloud_type?
      end

      def itsm_to_esm? # specific to itsm to esm cloud type changed
        defined?(@itsm_to_esm) ? @itsm_to_esm : @itsm_to_esm = !db_essentials_plan? && cb_esm_cloud_type?
      end

      def msp_cloud_type_changed?
        db_msps_plan? && !msps_cloud_change?
      end

      def cloud_type_changed_to_msp?
        !db_msps_plan? && msps_cloud_change?
      end

      def cb_cloud_type # abstract whether cloud type is itsm to esm
        @cloud_type ||= cb_itsm_cloud_type? ? ITSM : ESM
      end

      def cb_ba_addon_plan?
        ::Subscription.business_agents_addon_plan?(cb_plan_name)
      end

      def agents_to_convert
        current_account.full_time_agents.includes(:user).where.not(user_id: full_time_admins)
      end

      def hash_dump
        {
          cloud_type_change: cloud_type_change?,
          esm_to_itsm: esm_to_itsm?,
          itsm_to_esm: itsm_to_esm?,
          cb_itsm_cloud_type: cb_itsm_cloud_type?,
          cb_esm_cloud_type: cb_esm_cloud_type?,
          cb_cloud_type: cb_cloud_type,
          agent_limit: calculated_agents_count,
          business_agents: calculated_business_agents_count,
          cb_ba_addon_plan: cb_ba_addon_plan?,
          unused_licenses: unused_licenses_count
        }
      end

      private

      def current_account
        @current_account ||= Account.current
      end

      def db_essentials_plan?
        defined?(@essentials_plan) ? @essentials_plan : @essentials_plan = (old_subscription.plan_id == SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:businessteampro])
      end

      def db_msps_plan?
        (old_subscription.plan_id == SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:core])
      end

      def msps_cloud_change?
        CLOUD_TYPES[:msps].include?(cb_plan_name)
      end

      def cb_itsm_cloud_type? # specific to whether the plan is itsm cloud type
        defined?(@itsm_cloud_type) ? @itsm_cloud_type : @itsm_cloud_type = CLOUD_TYPES[:itsm].include?(cb_plan_name)
      end

      def cb_esm_cloud_type? # specific to whether the plan is esm cloud type
        defined?(@esm_cloud_type) ? @esm_cloud_type : @esm_cloud_type = CLOUD_TYPES[:esm].include?(cb_plan_name)
      end

      def cb_plan_name
        @plan_name ||= cb_plan_id.split("_")[0].downcase
      end

      def calculated_agents_count
        cb_ba_addon_plan? ? full_time_admins.count : full_time_agents_count
      end

      def full_time_agents_count
        @full_time_agents ||= current_account.full_time_agents.count
      end

      def full_time_admins
        @full_time_admins ||= current_account.multi_workspace_mode? ? agents_with_global_roles : agents_with_admin_privileges
      end

      def default_user_role_condition
        {workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}
      end

      def agents_with_global_roles
        full_time_agents_with_admin_priv(default_user_role_condition).map(&:id)
      end

      def agents_with_admin_privileges
        role_ids = current_account.get_roles_for_privileges(::Ubx::Constants::AGENT_CONVERSION_PRIVILEGES)
        full_time_agents_with_admin_priv(default_user_role_condition.merge({role_id: role_ids}))
      end

      def full_time_agents_with_admin_priv(user_role_condition)
        current_account.technicians.joins([:agent, :user_roles]).where(agents: {occasional: false, license_type: Agent.license_types['it_agent']}, user_roles: user_role_condition).distinct
      end

      def calculated_business_agents_count
        cb_ba_addon_plan? ? full_time_non_admins_count : 0
      end

      def full_time_non_admins_count
        full_time_agents_count - full_time_admins.count
      end

      def unused_licenses_count
        subscribed_agent_licenses_count ? subscribed_agent_licenses_count - full_time_agents_count : 0
      end

      def subscribed_agent_licenses_count
        @subscribed_agent_licenses_count ||= current_account.subscription.agent_limit
      end
    end
  end
end
