# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ApiAgentsController, type: :validation, v2_controller: true do
  include GroupHelper

  describe 'agent_workspace_group_delegator#validate_user_workspace_mapping' do
    before_all do
      @account = Account.fetch_by_id(@account.id).make_current
      @primary_ws = Workspace.primary_workspace
      SeedFu::PopulateSeed.populate(nil, ['001_roles.rb'])
      @non_primary_ws = Workspace.new(name: Faker::Lorem.characters(number: 8), template_type: Workspace::TEMPLATE_TYPE[:it], state: Workspace::WORKSPACE_STATE[:active], account_id: @account.id, display_id: (@account.workspaces.maximum(:display_id) + 3))
      @non_primary_ws.save!
      @group1 = create_group(@account, workspace_id: @non_primary_ws.display_id)
      @agent_not_in_non_primary_ws = add_agent(@account, {
        role_ids: [fetch_agent_role.id],
        workspace_info: [{ workspace_id: @primary_ws.display_id, observer_of: [], member_of: [], roles: [{ role_id: fetch_agent_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }] }]
      })
      ws_info = { workspace_info: [{ workspace_id: @non_primary_ws.display_id, observer_of: [], member_of: [@group1.id], roles: [{ role_id: fetch_agent_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }] }], role: fetch_agent_role.id }
      @non_primary_ws_user = add_agent(@account, ws_info).make_current
    end
    context 'when agent is not part of the workspace' do
      it 'adds error on :observer_of' do
        record = {
          workspace_id: @non_primary_ws.display_id,
          observer_of: [@group1.id],
          member_of: nil
        }
        delegator = AgentWorkspaceGroupDelegator.new(record, @agent_not_in_non_primary_ws.agent, @non_primary_ws_user)
        expect(delegator).not_to be_valid
        expect(delegator.errors[:observer_of]).not_to be_empty
        expect(delegator.errors[:member_of]).to be_empty
        error = delegator.errors.where(:observer_of).first
        expect(error).not_to be_nil
        expect(error.options).to include(message: :agent_not_in_workspace)
      end

      it 'adds error on :member_of' do
        record = {
          workspace_id: @non_primary_ws.display_id,
          member_of: [@group1.id],
          observer_of: nil
        }
        delegator = AgentWorkspaceGroupDelegator.new(record, @agent_not_in_non_primary_ws.agent, @non_primary_ws_user)
        expect(delegator).not_to be_valid
        expect(delegator.errors[:member_of]).not_to be_empty
        expect(delegator.errors[:observer_of]).to be_empty
        error = delegator.errors.where(:member_of).first
        expect(error).not_to be_nil
        expect(error.options).to include(message: :agent_not_in_workspace)
      end
    end
  end

  def fetch_agent_role
    @agent_role ||= begin
      agent_role = @account.roles.find_by(name: Helpdesk::Roles::GENERIC_SIGNUP_ITSM_ROLES[0][0])
      agent_role = @account.roles.find_by(name: SpecConstants::AGENT) if agent_role.blank?
      agent_role
    end
  end
end
