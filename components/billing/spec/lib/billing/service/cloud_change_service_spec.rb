# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe Billing::Service::CloudChangeService do

  context 'Cloud change service is called from executor worker' do

    it 'Should create IT workspace roles' do
      ::Subscription::CloudTypes.set_current_as(:esm)
      allow_any_instance_of(Subscription).to(receive(:plan_id).and_return(SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:businessteampro]))
      expect(SeedFu::PopulateSeed).to(receive(:populate).with(Itil::FeatureConstants::FIXTURE_PATHS, ['001b_roles_itsm.rb']))
      it_agent_role = Helpdesk::Roles::GENERIC_SIGNUP_ROLES.find { |a| a[0] == Itil::RolesConstants::IT_AGENT_ROLE_NAME }
      role_params = {
        account_id: @account.id,
        name: it_agent_role[0],
        default: true,
        privilege_list: it_agent_role[1],
        description: it_agent_role[2],
        modules_scope: get_scopes(it_agent_role[1]),
        role_type: it_agent_role[4] || Role::ROLE_TYPES[:admin_and_data]
      }
      allow(RoleUpdateService).to receive(:new).and_call_original
      cloud_change_helper = Billing::Helper::CloudTypeChangeHelper.new(@account.subscription, 'enterprise_monthly')
      Billing::Service::CloudChangeService.new(cloud_change_helper).call
      expect(RoleUpdateService).to have_received(:new).with(hash_including(role_params: role_params))
    end

    it 'Should create IT workspace role when role does not exist' do
      ::Subscription::CloudTypes.set_current_as(:esm)
      allow_any_instance_of(Subscription).to(receive(:plan_id).and_return(SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:businessteampro]))
      expect(SeedFu::PopulateSeed).to(receive(:populate).with(Itil::FeatureConstants::FIXTURE_PATHS, ['001b_roles_itsm.rb']))
      it_agent_role = Helpdesk::Roles::GENERIC_SIGNUP_ROLES.find { |a| a[0] == Itil::RolesConstants::IT_AGENT_ROLE_NAME }

      # Stub find_by to return nil to simulate role not existing
      allow(Account.current.roles).to receive(:find_by).and_call_original
      allow(Account.current.roles).to receive(:find_by).with(name: it_agent_role[0]).and_return(nil)

      role_params = {
        account_id: @account.id,
        name: it_agent_role[0],
        default: true,
        privilege_list: it_agent_role[1],
        description: it_agent_role[2],
        modules_scope: get_scopes(it_agent_role[1]),
        role_type: it_agent_role[4] || Role::ROLE_TYPES[:admin_and_data]
      }
      allow(RoleCreateService).to receive(:new).and_call_original
      cloud_change_helper = Billing::Helper::CloudTypeChangeHelper.new(@account.subscription, 'enterprise_monthly')
      Billing::Service::CloudChangeService.new(cloud_change_helper).call
      expect(RoleCreateService).to have_received(:new).with(hash_including(role_params: role_params))
    end

    it 'Should create ticket incident and service request picklist values' do
      ::Subscription::CloudTypes.set_current_as(:esm)
      allow_any_instance_of(Subscription).to(receive(:plan_id).and_return(SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:businessteampro]))
      ticket_type_field = current_account.ticket_fields.find_by(field_type: 'default_ticket_type')
      ticket_type_field.picklist_values.where(value: [TicketConstants::INCIDENT, TicketConstants::SERVICE_REQUEST])&.destroy_all
      expect(ticket_type_field.picklist_values.where(value: [TicketConstants::INCIDENT, TicketConstants::SERVICE_REQUEST]).count).to be 0
      cloud_change_helper = Billing::Helper::CloudTypeChangeHelper.new(@account.subscription, 'enterprise_monthly')
      Billing::Service::CloudChangeService.new(cloud_change_helper).call
      current_account.reload
      current_account.ticket_fields.reload
      ticket_type_field = current_account.ticket_fields.find_by(field_type: 'default_ticket_type')
      expect(ticket_type_field.picklist_values.where(value: [TicketConstants::INCIDENT, TicketConstants::SERVICE_REQUEST]).count).to be 2
    end

    it 'Should reassign roles to agents' do
      ::Subscription::CloudTypes.set_current_as(:esm)
      allow_any_instance_of(Subscription).to(receive(:plan_id).and_return(SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:businessteampro]))
      full_time_agents = []
      (1..5).each do
        full_time_agents << add_test_agent(@account, user_roles_attributes: [{"role_id": @account.roles.second.id, "assignment_scope": "entire_helpdesk", "workspace_id": Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}])
      end
      cloud_change_helper = Billing::Helper::CloudTypeChangeHelper.new(@account.subscription, 'enterprise_monthly')
      Billing::Service::CloudChangeService.new(cloud_change_helper).call
      expect(full_time_agents.map(&:agent).all? { |agent| agent.license_type.eql?('business_agent') }).to be true
    end

    it 'Should not reassign roles to agents' do
      ::Subscription::CloudTypes.set_current_as(:esm)
      allow_any_instance_of(Subscription).to(receive(:plan_id).and_return(SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:businessteampro]))
      full_time_agents = []
      (1..5).each do
        full_time_agents << add_test_agent(@account, user_roles_attributes: [{"role_id": @account.roles.second.id, "assignment_scope": "entire_helpdesk", "workspace_id": Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}])
      end
      cloud_change_helper = Billing::Helper::CloudTypeChangeHelper.new(@account.subscription, 'starter_monthly')
      Billing::Service::CloudChangeService.new(cloud_change_helper).call
      expect(full_time_agents.map(&:agent).all? { |agent| agent.license_type.eql?('business_agent') }).to be false
    end
  end

  private

  def get_scopes(privileges)
    scopes = {}
    Helpdesk::Roles::ALL_SCOPE_PERMISSION_MAP.each do |permission, scope_id|
      scopes[permission] = scope_id if privileges.include?(permission)
    end
    scopes
  end
end
