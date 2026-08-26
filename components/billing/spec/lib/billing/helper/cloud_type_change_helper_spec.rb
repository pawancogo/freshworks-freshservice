# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Billing::Helper::CloudTypeChangeHelper do
  include UsersHelper
  include GroupHelper
  include RolesHelper
  include WorkspaceHelper
  include ControllerTestHelper
  include ::Ubx::Constants


  context 'verify cloud helper data' do # this case wont come from CB. But for External use
    it 'esm to itsm' do
      ::Subscription::CloudTypes.set_current_as(:esm)
      allow_any_instance_of(Subscription).to(receive(:plan_id).and_return(SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:businessteampro]))
      primary_ws_id = @account.workspaces.primary_workspace.display_id
      global_ws_id = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      account_admin_role_id = @account.roles.account_admin_role.id
      full_time_account_admins = []
      full_time_agents = []
      exisiting_agents_count = @account.full_time_agents.count
      (1..5).each do
        full_time_account_admins << add_test_agent(@account, user_roles_attributes: [{"role_id": account_admin_role_id, "assignment_scope": "entire_helpdesk", "workspace_id": global_ws_id}, {"role_id": account_admin_role_id, "assignment_scope": "entire_helpdesk", "workspace_id": primary_ws_id}])
      end
      (1..5).each do
        full_time_agents << add_test_agent(@account, user_roles_attributes: [{"role_id": @account.roles.second.id, "assignment_scope": "entire_helpdesk", "workspace_id": primary_ws_id}])
      end
      (1..3).each do
        add_test_agent(@account, {occasional: true, user_roles_attributes: [{"role_id": @account.roles.second.id, "assignment_scope": "entire_helpdesk", "workspace_id": primary_ws_id}]})
      end
      (1..2).each do
        add_test_agent(@account, {occasional: true, user_roles_attributes: [{"role_id": account_admin_role_id, "assignment_scope": "entire_helpdesk", "workspace_id": global_ws_id}, {"role_id": account_admin_role_id, "assignment_scope": "entire_helpdesk", "workspace_id": primary_ws_id}]})
      end
      cloud_change_helper = Billing::Helper::CloudTypeChangeHelper.new(@account.subscription, "enterprise_monthly")
      data = cloud_change_helper.hash_dump
      expect(data).to be_eql({cloud_type_change: true, esm_to_itsm: true, itsm_to_esm: false, cb_itsm_cloud_type: true, cb_esm_cloud_type: false, cb_cloud_type: "ITSM", agent_limit: full_time_account_admins.count + exisiting_agents_count, business_agents: full_time_agents.count, cb_ba_addon_plan: true, unused_licenses: 0})
    end
    it 'esm to itsm non business agent addon plan' do
      ::Subscription::CloudTypes.set_current_as(:esm)
      allow_any_instance_of(Subscription).to(receive(:plan_id).and_return(SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:businessteampro]))
      primary_ws_id = @account.workspaces.primary_workspace.display_id
      global_ws_id = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      account_admin_role_id = @account.roles.account_admin_role.id
      full_time_account_admins = []
      full_time_agents = []
      exisiting_agents_count = @account.full_time_agents.count
      (1..5).each do
        full_time_account_admins << add_test_agent(@account, user_roles_attributes: [{"role_id": account_admin_role_id, "assignment_scope": "entire_helpdesk", "workspace_id": global_ws_id}, {"role_id": account_admin_role_id, "assignment_scope": "entire_helpdesk", "workspace_id": primary_ws_id}])
      end
      (1..5).each do
        full_time_agents << add_test_agent(@account, user_roles_attributes: [{"role_id": @account.roles.second.id, "assignment_scope": "entire_helpdesk", "workspace_id": primary_ws_id}])
      end
      (1..3).each do
        add_test_agent(@account, {occasional: true, user_roles_attributes: [{"role_id": @account.roles.second.id, "assignment_scope": "entire_helpdesk", "workspace_id": primary_ws_id}]})
      end
      (1..2).each do
        add_test_agent(@account, {occasional: true, user_roles_attributes: [{"role_id": account_admin_role_id, "assignment_scope": "entire_helpdesk", "workspace_id": global_ws_id}, {"role_id": account_admin_role_id, "assignment_scope": "entire_helpdesk", "workspace_id": primary_ws_id}]})
      end
      cloud_change_helper = Billing::Helper::CloudTypeChangeHelper.new(@account.subscription, "starter_monthly")
      data = cloud_change_helper.hash_dump
      expect(data).to be_eql({cloud_type_change: true, esm_to_itsm: true, itsm_to_esm: false, cb_itsm_cloud_type: true, cb_esm_cloud_type: false, cb_cloud_type: "ITSM", agent_limit: full_time_account_admins.count + full_time_agents.count + exisiting_agents_count, business_agents: 0, cb_ba_addon_plan: false, unused_licenses: 0})
    end
    it 'itsm to esm' do
      ::Subscription::CloudTypes.set_current_as(:itsm)
      @account.subscription.plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:enterprise]
      @account.subscription.save(validate: false)
      @account.clear_subscription_from_cache
      cloud_change_helper = Billing::Helper::CloudTypeChangeHelper.new(@account.subscription, "businessteampro_monthly")
      data = cloud_change_helper.hash_dump
      expect(data).to be_eql({cloud_type_change: true, esm_to_itsm: false, itsm_to_esm: true, cb_itsm_cloud_type: false, cb_esm_cloud_type: true, cb_cloud_type: "ESM", agent_limit: @account.full_time_agents.count, business_agents: 0, cb_ba_addon_plan: false, unused_licenses: 0})
    end
    it 'itsm to esm non business agent plan' do
      ::Subscription::CloudTypes.set_current_as(:esm)
      @account.subscription.plan_id = SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:starter]
      @account.subscription.save(validate: false)
      @account.clear_subscription_from_cache
      cloud_change_helper = Billing::Helper::CloudTypeChangeHelper.new(@account.subscription, "businessteampro_monthly")
      data = cloud_change_helper.hash_dump
      expect(data).to be_eql({cloud_type_change: true, esm_to_itsm: false, itsm_to_esm: true, cb_itsm_cloud_type: false, cb_esm_cloud_type: true, cb_cloud_type: "ESM", agent_limit: @account.full_time_agents.count, business_agents: 0, cb_ba_addon_plan: false, unused_licenses: 0})
    end
  end
end
