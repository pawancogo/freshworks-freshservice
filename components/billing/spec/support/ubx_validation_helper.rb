# frozen_string_literal: true
module Billing::UbxValidationHelper
  def subscription_change_params(params = {})
    {
      request:
        {
          plan_quantity: params.dig(:plan_quantity) || nil,
          plan_id: params.dig(:plan_id) || 'enterprise_annual',
          addons: params.dig(:addons) || [],
          end_of_term: params.dig(:end_of_term) || false,
          product_misc: params.dig(:product_misc) || {}
        },
      current_subscription: params.dig(:current_subscription) || {}
    }
  end

  def non_recurring_addon_params(params = {})
    {
      organisation_id: params.fetch(:organisation_id, 12344555),
      quantity: params.fetch(:quantity, 1),
      bundle_id: params.fetch(:bundle_id, 9999999),
      currency: params.fetch(:currency, 'USD'),
      addon_id: params.fetch(:addon_id, 'fs_orch_pack'),
      online: params.fetch(:online, false),
      product_misc: params.fetch(:product_misc, {})
    }
  end

  def entities_count(entities_hash)
    (entities_hash.each_with_object({}) do |(entity, count), result|
      result[entity] = I18n.t('activerecord.errors.ubx.entities_count',  count: count, entity: I18n.t("js_translations.downgrade_policy.#{entity}") )
    end).values.join(', ')
  end

  def error_entity_msg(entities)
    entities.each_with_object([]) { |entity, result| result << I18n.t("js_translations.downgrade_policy.#{entity}") }.join(', ')
  end

  def hash_dump(agent_limit, business_agents, occasional_agents, unused_licenses, cb_ba_addon_plan, addons_arr)
    {
      cb_ba_addon_plan: cb_ba_addon_plan,
      agent_limit: agent_limit,
      unused_licenses: unused_licenses,
      business_agents: business_agents,
      addons: addons_arr,
      occasional_agents: occasional_agents
    }
  end

  def plan_change_api_response(data)
    {
      subscription: {
        plan_quantity: plan_quantity(data),
        addons: addons(data),
      },
      confirmation_content: {
        content: confirmation_content(data)
      }
    }
  end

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
        type: 'text',
        content: I18n.t('essentials_plan.plan_change_note'),
        weight: 'bold'
      },
      {
        type: 'table',
        headers: [
          I18n.t('essentials_plan.current_license_type'),
          I18n.t('essentials_plan.modified_license_type'),
          I18n.t('essentials_plan.no_of_licenses_affected')
        ],
        content: plan_change_table_content(data)
      },
      {
        type: 'textWithLink',
        content: [
          {
            type: 'text',
            content: plan_change_info(data),
            size: 'medium'
          },
          {
            type: 'link',
            content: I18n.t('js_translations.downgrade_policy.esm_to_itsm.learn_more_about_impacts'),
            href: I18n.t('essentials_plan.plan_switch_learn_more_url'),
            size: 'medium',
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
    occasional_agents_count = data[:occasional_agents]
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
  # rubocop:disable Cop/CopDisableFinder, Metrics/AbcSize
  def create_test_agents(non_admins, occasional)
    allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(false)
    full_time_account_admins = []
    full_time_agents = []
    occasional_agents = []
    privleges_list = ::Ubx::Constants::AGENT_CONVERSION_PRIVILEGES.dup
    privleges_list << :manage_canned_responses
    privleges_list.each do |privilege|
      test_role = create_role({ name: "role with #{privilege.to_s}", role_type: Role::ROLE_TYPES[:admin], privilege_list: [:view_admin, privilege] } )
      ws_info = {
        workspace_info: [
        {workspace_id: @primary_ws_id, observer_of: [], member_of: [], roles:[{role_id: test_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]}
        ]
      }
      full_time_account_admins << add_test_esm_agent(@account, ws_info)
    end
    if non_admins
      (1..5).each do
        ws_info = {
          workspace_info: [
          {workspace_id: @primary_ws_id, observer_of: [], member_of: [], roles:[{role_id: @account.roles.second.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk']}]}
          ]
        }
        full_time_agents << add_test_esm_agent(@account, ws_info)
      end
    end
    if occasional
      (1..3).each do
        occasional_agents << add_test_agent(@account, {occasional: true, user_roles_attributes: [{'role_id': @account.roles.second.id, 'assignment_scope': 'entire_helpdesk', 'workspace_id': @primary_ws_id}]})
      end
      (1..2).each do
        occasional_agents << add_test_agent(@account, {occasional: true, user_roles_attributes: [{'role_id': @account_admin_role_id, 'assignment_scope': 'entire_helpdesk', 'workspace_id': @global_ws_id}, {'role_id': @account_admin_role_id, 'assignment_scope': 'entire_helpdesk', 'workspace_id': @primary_ws_id}]})
      end
    end
    allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
    @account.reload
    {full_time_account_admins: full_time_account_admins, full_time_agents: full_time_agents, occasional_agents: occasional_agents}
  end
  # rubocop:enable Cop/CopDisableFinder, Metrics/AbcSize
  def cleanup_agents(agents_hash)
    agents_hash[:full_time_account_admins].each do |agent|
      agent.delete
    end
    agents_hash[:full_time_agents]&.each do |agent|
      agent.delete
    end
    agents_hash[:occasional_agents]&.each do |agent|
      agent.delete
    end
    @account.reload
  end

  def full_time_agents_count
    @full_time_agents ||= current_account.full_time_agents.count
  end

  def full_time_admins
    @full_time_admins ||= current_account.multi_workspace_mode? ? agents_with_global_roles : agents_with_admin_privileges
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

  def full_time_non_admins_count
    full_time_agents_count - full_time_admins.count
  end

  def default_user_role_condition
    {workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}
  end
end
