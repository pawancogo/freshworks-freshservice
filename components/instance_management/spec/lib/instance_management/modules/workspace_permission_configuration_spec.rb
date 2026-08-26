# frozen_string_literal: true
require 'spec_helper'

RSpec.describe InstanceManagement::Modules::WorkspacePermissionConfiguration do
  let(:configuration) { described_class.new }
  let(:workspace) { double('Workspace', display_id: 1) }
  let(:user) { double('User', id: 1, agent: double('Agent', id: 2)) }
  let(:agent) { double('Agent', id: 2, user: user) }
  let(:workspace_privilege) { double('WorkspacePrivilege', id: 10, user: user) }
  let(:workspace_privileges) { double('Relation') }
  let(:blueprint) { class_double('WorkspacePrivilegeBlueprint') }
  let(:roles_info) do
    [
      { role: 'role1', scope: User::SCOPE_MAPPING_TOKEN_BY_KEY[:spec_g], groups: %w(group1 group2) },
      { role: 'role2', scope: User::SCOPE_MAPPING_TOKEN_BY_KEY[:global] }
    ]
  end

  before do
    stub_const('WorkspacePrivilegeBlueprint', blueprint)
    allow(Workspace).to receive(:current).and_return(workspace)
    allow(workspace).to receive(:workspace_privileges).and_return(workspace_privileges)
    allow(workspace_privileges).to receive(:joins).with(:user).and_return(workspace_privileges)
    allow(workspace_privileges).to receive(:where).with(users: { helpdesk_agent: true, deleted: false }).and_return([workspace_privilege])
    allow(Agent).to receive(:find).and_return(agent)
    allow(agent).to receive(:user).and_return(user)
    allow(user).to receive(:workspace_privileges).and_return(workspace_privileges)
    allow(workspace_privileges).to receive(:find_by).and_return(nil)
    allow(workspace_privileges).to receive(:create!).and_return(workspace_privilege)
    allow(configuration).to receive(:resolve) do |type, value|
      case type
      when :AgentConfiguration then 2
      when :AgentGroupConfiguration then (value == 'group1') ? 101 : 102
      when :RoleConfiguration then (value == 'role1') ? 201 : 202
      else value
      end
    end
    allow(User).to receive(:current).and_return(user)
    allow(Agents::MapGroupsAndRoles).to receive(:new).and_return(double(update_agent: true))
    allow(configuration).to receive(:import_result).and_return(:completed)
  end

  describe '#scoper' do
    it 'returns workspace privileges for helpdesk agents' do
      expect(configuration.scoper).to eq([workspace_privilege])
    end
  end

  describe '#export' do
    it 'renders workspace privilege using blueprint' do
      expect(WorkspacePrivilegeBlueprint).to receive(:render_as_hash).with(workspace_privilege, view: :config_export)
      configuration.export(workspace_privilege)
    end
  end

  describe '#import' do
    let(:model_hash) do
      {
        user: 'agent_api_name',
        member_of: %w( group1 group2),
        observer_of: ['group2'],
        roles_info: roles_info
      }
    end

    it 'creates workspace privilege if not found' do
      expect(workspace_privileges).to receive(:create!).with(
        workspace_id: workspace.display_id,
        skip_user_workspace_addition_email: false,
        api_name: 'api_name'
      )
      configuration.import(nil, 'api_name', model_hash)
    end

    it 'calls MapGroupsAndRoles with correct params' do
      expect(Agents::MapGroupsAndRoles).to receive(:new).with(
        user,
        hash_including(
          workspace_id: workspace.display_id,
          member_of: [101, 102],
          observer_of: [102],
          roles: array_including(
            hash_including(role_id: 201, group_id: 101),
            hash_including(role_id: 201, group_id: 102),
            hash_including(role_id: 202, group_id: nil)
          ),
          agent_id: 2
        )
      ).and_return(double(update_agent: true))
      configuration.import(nil, 'api_name', model_hash)
    end

    it 'returns :completed' do
      expect(configuration.import(nil, 'api_name', model_hash)).to eq(:completed)
    end

    it 'sets skip_user_workspace_addition_email to true if account_clone is true' do
      expect(workspace_privileges).to receive(:create!).with(
        workspace_id: workspace.display_id,
        skip_user_workspace_addition_email: true,
        api_name: 'api_name'
      )
      configuration.import(nil, 'api_name', {
        user: 'agent_api_name',
        member_of: ['group1'],
        observer_of: ['group2'],
        roles_info: roles_info
      }, { account_clone: true })
    end

    it 'handles nil member_of and observer_of gracefully' do
      expect(Agents::MapGroupsAndRoles).to receive(:new).with(
        user,
        hash_including(
          member_of: [],
          observer_of: []
        )
      ).and_return(double(update_agent: true))
      configuration.import(nil, 'api_name', {
        user: 'agent_api_name',
        member_of: nil,
        observer_of: nil,
        roles_info: roles_info
      })
    end

    it 'uses existing workspace privilege if present and does not create a new one' do
      allow(workspace_privileges).to receive(:find_by).and_return(workspace_privilege)
      expect(workspace_privileges).not_to receive(:create!)
      expect(Agents::MapGroupsAndRoles).to receive(:new).and_return(double(update_agent: true))
      expect(configuration).to receive(:import_result).with(:completed, workspace_privilege)
      configuration.import(nil, 'api_name', {
        user: 'agent_api_name',
        member_of: ['group1'],
        observer_of: ['group2'],
        roles_info: roles_info
      })
    end
  end

  describe 'private methods' do
    describe '#extract_roles_info' do
      it 'extracts and resolves roles with group and global scope' do
        result = configuration.send(:extract_roles_info, roles_info)
        expect(result).to include(
          { role_id: 201, scope: User::SCOPE_MAPPING_TOKEN_BY_KEY[:spec_g], group_id: 101, workspace_id: workspace.display_id },
          { role_id: 201, scope: User::SCOPE_MAPPING_TOKEN_BY_KEY[:spec_g], group_id: 102, workspace_id: workspace.display_id },
          { role_id: 202, scope: User::SCOPE_MAPPING_TOKEN_BY_KEY[:global], group_id: nil, workspace_id: workspace.display_id }
        )
      end
    end

    describe '#construct_hyperlink' do
      it 'returns agent URL' do
        expect(configuration.send(:construct_hyperlink, workspace_privilege)).to eq('/agents/2')
      end
    end

    describe '#fallback_url' do
      it 'returns agents index URL' do
        expect(configuration.send(:fallback_url, 1)).to eq('/agents')
      end
    end
  end
end
