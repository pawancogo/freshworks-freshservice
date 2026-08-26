# frozen_string_literal: true
module Billing
  module BlueprintHelpers
    module Subscription
      def plan_quantity(data)
        data[:cb_ba_addon_plan] ? data[:agent_limit] : data[:agent_limit] + data[:unused_licenses]
      end

      def addons(data)
        addons_arr = []
        business_agents_count = business_agents_count(data)
        addons_arr << business_agent_addon(data, business_agents_count) if data[:cb_ba_addon_plan] && business_agents_count > 0
        addons_arr
      end

      def confirmation_content(data)
        [
          {
            type: "text",
            content: I18n.t('essentials_plan.plan_change_note'),
            weight: "bold"
          },
          {
            type: "table",
            headers: [
              I18n.t('essentials_plan.current_license_type'),
              I18n.t('essentials_plan.modified_license_type'),
              I18n.t('essentials_plan.no_of_licenses_affected')
            ],
            content: plan_change_table_content(data)
          },
          {
            type: "textWithLink",
            content: [
              {
                type: "text",
                content: plan_change_info(data),
                size: "medium"
              },
              {
                type: "link",
                content: I18n.t('js_translations.downgrade_policy.esm_to_itsm.learn_more_about_impacts'),
                href: I18n.t('essentials_plan.plan_switch_learn_more_url'),
                size: "medium",
                newTab: true
              }
            ]
          }
        ]
      end

      def plan_change_info(data)
        data[:cb_ba_addon_plan] ? I18n.t('essentials_plan.pro_enterprise_plan_change_info') : I18n.t('essentials_plan.starter_growth_plan_change_info')
      end

      def business_agent_addon(data, business_agents_count)
        {
          id: ::SubscriptionPlan::BUSINESS_AGENT_ADDON_ID,
          quantity: business_agents_count
        }
      end

      def business_agents_count(data)
        data[:business_agents] + data[:unused_licenses]
      end

      def plan_change_table_content(data)
        content_arr = [
          [
            admin_business_agents_text(data),
            I18n.t('essentials_plan.it_agents_on_new_plan'),
            I18n.t('essentials_plan.agent_limit', agent_limit: plan_quantity(data))
          ]
        ]
        business_agents_count = business_agents_count(data)
        content_arr << business_agent_content(data, business_agents_count) if data[:cb_ba_addon_plan] && business_agents_count > 0
        occasional_agents_count = Account.current.agents.occasional_agents.count
        content_arr << occasional_agents_content(occasional_agents_count) if occasional_agents_count > 0
        content_arr
      end

      def admin_business_agents_text(data)
        data[:cb_ba_addon_plan] ? I18n.t('essentials_plan.business_agents_with_admin') : I18n.t('essentials_plan.business_agents')
      end

      def business_agent_content(data, business_agents_count)
        [
          I18n.t('essentials_plan.business_agents_without_admin'),
          I18n.t('essentials_plan.business_agents_addon'),
          I18n.t('essentials_plan.business_agents_count', business_agents: business_agents_count)
        ]
      end

      def occasional_agents_content(occasional_agents_count)
        [
          I18n.t('essentials_plan.occasional_business_agents'),
          I18n.t('essentials_plan.occasional_it_agents'),
          occasional_agents_count
        ]
      end
    end
  end
end
