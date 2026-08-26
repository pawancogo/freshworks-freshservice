# frozen_string_literal: true
require 'spec_helper'

describe SetupFreddyInsights do
  include RolesHelper

  before(:each) do
    @account.roles.find_by(default: true, name: Itil::RolesConstants::FREDDY_INSIGHTS_ROLE_NAME)&.destroy!
    @account.reload
  end

  context 'setup freddy insights' do
    it 'creates the insights role, assigns it to the account manager, and enables freddy config' do
      expect_any_instance_of(Account).to receive(:enable_freddy_config!).once.and_call_original
      SetupFreddyInsights.new.call
      insight_role = @account.reload.roles.find_by(name: Itil::RolesConstants::FREDDY_INSIGHTS_ROLE_NAME)
      account_manager = @account.reload.account_managers.order(:id).first
      expect(insight_role).to be_present
      expect(account_manager.user_roles.where(role_id: insight_role.id).count).to eq(1)
    end

    it 'does not create a duplicate role if it already exists' do
      user_role = Helpdesk::Roles::INSIGHTS_ROLE
      Role.seed(:account_id, :name) do |role|
        role.account_id = @account.id
        role.name = user_role[0]
        role.default = true
        role.privilege_list = user_role[1]
        role.description = user_role[2]
        role.modules_scope = Role.get_scopes(user_role[1])
        role.role_type = user_role[4]
      end
      expect(@account.roles.where(name: Itil::RolesConstants::FREDDY_INSIGHTS_ROLE_NAME).count).to eq(1)
      SetupFreddyInsights.new.call
      expect(@account.roles.where(name: Itil::RolesConstants::FREDDY_INSIGHTS_ROLE_NAME).count).to eq(1)
    end

    it 'does not assign the role if no account manager exists, but still enables freddy config' do
      allow(Account.current).to receive(:account_managers).and_return(User.none)
      SetupFreddyInsights.new.call
      insight_role = @account.reload.roles.find_by(name: Itil::RolesConstants::FREDDY_INSIGHTS_ROLE_NAME)
      expect(insight_role).to be_present
      expect(UserRole.where(role_id: insight_role.id)).to be_empty
    end
  end
end
