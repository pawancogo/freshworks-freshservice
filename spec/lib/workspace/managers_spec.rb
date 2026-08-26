# frozen_string_literal: false
require 'spec_helper'

RSpec.describe Workspaces::Managers do
  include RolesHelper

  let(:workspace_manager) { Class.new { include Workspaces::Managers::Base }.new }
  let(:account) { Account.current }
  let(:user) { account.users.last }
  let(:agent) { user.agent }

  let(:admin_role) { account.roles.find_by(name: SpecConstants::ADMIN) }
  let(:supervisor_role) { account.roles.find_by(name: SpecConstants::SUPERVISOR) }

  def create_workspace(is_restricted = false)
    workspace = account.workspaces.create!(
      name: Faker::Name.name,
      account_id: account.id,
      state: Workspace::WORKSPACE_STATE[:active],
      template_type: Workspace::TEMPLATE_TYPE[:it]
    )
    workspace.update!(restricted: is_restricted)
    workspace
  end

  def populate_agent_workspace_privilege(workspace, current_user: nil, leader: nil)
    current_user ||= user
    role_ids = [
      { role_id: supervisor_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }
    ]
    role_ids.unshift({ role_id: admin_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }) if leader

    workspace_info = [{ workspace: workspace, observer_of: [], member_of: [], roles: role_ids }]
    add_user_to_workspace(current_user, workspace_info)
    ws_priv = current_user.workspace_privileges.find_by(workspace_id: workspace.display_id)
    ws_priv.update!(leader: leader) if leader
    ws_priv
  end

  def stub_roles_constant(value_to_stub)
    stub_const('Workspaces::Managers::RolesHandler::WORKSPACE_MANAGER_ROLES', value_to_stub)
  end

  describe '#mark_leader_flag' do
    let(:workspace) { create_workspace(false) }
    let(:privilege) { populate_agent_workspace_privilege(workspace) }

    context 'when workspace is restricted' do
      let(:workspace) { create_workspace(true) }

      it 'sets leader to true' do
        workspace_manager.send(:mark_leader_flag, privilege)
        expect(privilege.leader).to be(true)
      end
    end

    context 'when account is esm workspace manager' do
      it 'sets leader to true even if workspace is not restricted' do
        workspace_manager.send(:mark_leader_flag, privilege)
        expect(privilege.leader).to be(true)
      end
    end
  end

  context '#cached_default_role_ids' do
    it 'raises error for invalid agent type argument' do
      expect { described_class::Base.cached_default_role_ids(:invalid_agent_type) }.to(
        raise_error(ArgumentError, /Invalid agent type/)
      )
    end

    it 'builds and fetches data' do
      existing_roles = Role.where(name: Agent::WORKSPACE_MANAGER_DEFAULT_ROLES[:it_agent]).pluck(:name)
      non_existing_roles = Agent::WORKSPACE_MANAGER_DEFAULT_ROLES[:it_agent] - existing_roles
      non_existing_roles.each { |role_name| create_role(name: role_name) }
      role_ids = Role.where(name: Agent::WORKSPACE_MANAGER_DEFAULT_ROLES[:it_agent]).ids
      expect(described_class::Base.cached_default_role_ids(:it_agent)).to eq(role_ids)
    end

    # Classification: High Importance
    # Type: Edge Case
    # Scenario: ESM Cloud type logic for agent type mapping
    # Impact: Core business functionality for role assignment

    it 'uses cloud-based agent type for ESM Cloud accounts' do
      allow(::Account.current).to receive(:esm_cloud_type?).and_return(true)
      allow(::Workspaces::Managers::RolesHandler).to receive(:cloud_based_agent_type).with(:it_agent).and_return(:esm_it_agent)
      allow(::Workspaces::Managers::RolesHandler).to receive(:map_manager_role_names_to_ids).with(::Agent::WORKSPACE_MANAGER_DEFAULT_ROLES[:esm_it_agent]).and_return([1, 2, 3])

      result = described_class::Base.cached_default_role_ids(:it_agent)

      expect(::Workspaces::Managers::RolesHandler).to have_received(:cloud_based_agent_type).with(:it_agent)
      expect(::Workspaces::Managers::RolesHandler).to have_received(:map_manager_role_names_to_ids).with(::Agent::WORKSPACE_MANAGER_DEFAULT_ROLES[:esm_it_agent])
      expect(result).to eq([1, 2, 3])
    end

    it 'uses original agent type for non-ESM Cloud accounts' do
      allow(Account.current).to receive(:esm_cloud_type?).and_return(false)
      allow(::Workspaces::Managers::RolesHandler).to receive(:cloud_based_agent_type).with(:it_agent).and_return(:it_agent)
      allow(::Workspaces::Managers::RolesHandler).to receive(:map_manager_role_names_to_ids).with(::Agent::WORKSPACE_MANAGER_DEFAULT_ROLES[:it_agent]).and_return([1, 2, 3])

      result = described_class::Base.cached_default_role_ids(:it_agent)

      expect(::Workspaces::Managers::RolesHandler).to have_received(:cloud_based_agent_type).with(:it_agent)
      expect(::Workspaces::Managers::RolesHandler).to have_received(:map_manager_role_names_to_ids).with(::Agent::WORKSPACE_MANAGER_DEFAULT_ROLES[:it_agent])
      expect(result).to eq([1, 2, 3])
    end
  end

  context '#promote_or_demote_ws_manager' do
    let(:workspace_manager) { Class.new { include Workspaces::Managers::Base }.new }
    let(:account) { Account.current }
    let(:workspace_privilege) { FactoryBot.build_stubbed(:workspace_privilege) }
    let(:business_agent) { FactoryBot.build_stubbed(:agent, license_type: :business_agent) }
    let(:it_agent) { FactoryBot.build_stubbed(:agent, license_type: :business_agent, id: 10001  ) }
    let(:ws_admin_roles) do
      [
        instance_double(::Role, name: 'Business Team Supervisor', id: 1),
        instance_double(Role, name: 'Workspace Admin', id: 2),
        instance_double(::Role, name: 'IT Supervisor', id: 3)
      ]
    end
    let(:user_roles_in_ws) { [1, 3] }

    before do
      allow(described_class::RolesHandler).to(
        receive(:roles_name_to_id_mapping)
          .with(ws_admin_roles.map(&:name))
          .and_return(ws_admin_roles.map { |role| [role.name, role.id] }.to_h)
      )
      allow(account.workspaces).to receive(:single_workspace_mode).and_return(false)
    end

    context 'when single workspace mode is enabled' do
      before { allow(account.workspaces).to receive(:single_workspace_mode).and_return(true) }

      it 'does not promote or demote the workspace manager' do
        expect(workspace_manager).not_to receive(:promote_as_ws_manager)
        expect(workspace_manager).not_to receive(:demote_ws_manager)
        workspace_manager.promote_or_demote_ws_manager(it_agent, user_roles_in_ws, workspace_privilege)
      end
    end

    context 'when required roles exists' do
      it 'promotes the business agent with IT supervisor as workspace manager' do
        expect(workspace_manager).to receive(:promote_as_ws_manager).with(workspace_privilege)
        workspace_manager.promote_or_demote_ws_manager(business_agent, [1, 2], workspace_privilege)
      end

      it 'promotes the IT agent with IT supervisor as workspace manager' do
        expect(workspace_manager).to receive(:promote_as_ws_manager).with(workspace_privilege)
        workspace_manager.promote_or_demote_ws_manager(it_agent, [1, 2], workspace_privilege)
      end

      it 'promotes the business agent with business supervisor as workspace manager' do
        expect(workspace_manager).to receive(:promote_as_ws_manager).with(workspace_privilege)
        workspace_manager.promote_or_demote_ws_manager(business_agent, [2, 3], workspace_privilege)
      end
    end

    it 'demotes the user from workspace manager when user does not have all required roles for workspace manager' do
      user_roles_in_ws = [1]
      expect(workspace_manager).to receive(:demote_ws_manager).with(workspace_privilege)
      workspace_manager.promote_or_demote_ws_manager(it_agent, user_roles_in_ws, workspace_privilege)
    end
  end

  context 'RolesHandler' do

    subject { described_class::RolesHandler }

    context '#map_manager_role_names_to_ids' do
      it 'returns returns ids for the given role names' do
        allow(described_class::Cache).to(
          receive(:manager_roles_ids_mapping).and_return({ 'role1' => 1, 'role2' => 2 })
        )
        expect(subject.map_manager_role_names_to_ids(%w[role1 role2])).to eq([1, 2])
      end

      it 'raises error when roles are not seeded' do
        allow(described_class::Cache).to(
          receive(:manager_roles_ids_mapping).and_raise(described_class::EssentialRolesNotSeededError)
        )
        expect { subject.map_manager_role_names_to_ids(%w[role1 role2]) }.to(
          raise_error(described_class::EssentialRolesNotSeededError)
        )
      end
    end

    context '#roles_name_to_id_mapping' do
      before_all do
        @sample_roles = [ create_role(name: 'ws_manager_sample_role1'), create_role(name: 'ws_manager_sample_role2') ]
      end

      it 'returns a mapping of role names to ids' do
        expect(subject.roles_name_to_id_mapping(@sample_roles.map(&:name))).to(
          eq(@sample_roles.map { |role| [role.name, role.id] }.to_h)
        )
      end

      it 'raises error when roles are not present' do
        expect { subject.roles_name_to_id_mapping(%w[ws_manager_sample_role1 ws_manager_sample_role3]) }.to(
          raise_error(StandardError, /Some roles from \["ws_manager_sample_role1", "ws_manager_sample_role3"\] are missing in account/)
        )
      end
    end

    context '#build_default_manager_roles' do
      it 'returns a set of all roles considering it & business license type' do
        sample_roles_config = {
          it_agent: [{ one_of: %w[role1 role6], default: 'role6' }, { all_of: %w[role2 role8] }],
          business_agent: [{ one_of: %w[role1 role3], default: 'role1' }, { all_of: %w[role2 role4] }]
        }
        stub_roles_constant(sample_roles_config)
        expected_config = { it_agent: %w[role6 role2 role8], business_agent: %w[role1 role2 role4] }
        expect(subject.build_default_manager_roles).to(eq(expected_config))
      end

      it 'raises error when there is no default role in one_of mapping' do
        invalid_config_with_no_default_key = {
          business_agent: [{ one_of: %w[role1 role3] }],
          it_agent: [{ all_of: %w[role2 role8] }]
        }
        stub_roles_constant(invalid_config_with_no_default_key)
        expect { subject.build_default_manager_roles }.to(
          raise_error(StandardError, /Invalid role configuration: one_of should have a default value/)
        )
      end

      it 'raises error when there is no one_of / all_of mapping' do
        invalid_config_with_invalid_key = {
          business_agent: [{ some_invalid_key: %w[role1 role3] }],
          it_agent: [{ all_of: %w[role2 role8] }]
        }
        stub_roles_constant(invalid_config_with_invalid_key)
        expect { subject.build_default_manager_roles }.to(
          raise_error(StandardError, /Invalid role configuration for config: {some_invalid_key: \["role1", "role3"\]}/)
        )
      end
    end

    context '#manager_roles_exists?' do
      let(:agent_license_type) { :business_agent }
      let(:agent_roles) { [1, 2] }
      let(:manager_role_ids) { [1, 2] }

      before do
        stub_roles_constant({
                              business_agent: [{ one_of: %w[role1 role3] }, { all_of: %w[role2 role4] }]
                            })
        allow(subject).to receive(:map_manager_role_names_to_ids).with(%w[role1 role3]).and_return([1, 3])
        allow(subject).to receive(:map_manager_role_names_to_ids).with(%w[role2 role4]).and_return([2, 4])
      end

      it 'returns false when agent_roles is empty' do
        expect(subject.manager_roles_exists?(agent_license_type, [])).to be(false)
      end

      it 'returns false when one of role in all_of mapping is missing' do
        expect(subject.manager_roles_exists?(agent_license_type, [1, 2])).to be(false)
      end

      it 'returns false when all roles in all_of mapping is missing' do
        expect(subject.manager_roles_exists?(agent_license_type, [2, 4])).to be(false)
      end

      it 'returns false when mapping roles names to ids fails because its not seeded' do
        allow(subject).to(receive(:map_manager_role_names_to_ids)).and_raise(described_class::EssentialRolesNotSeededError)
        expect(subject.manager_roles_exists?(agent_license_type, [1, 2, 4])).to be(false)
      end

      it 'returns false if the role config has invalid keys' do
        stub_roles_constant({
                              business_agent: [{ invalid_key: %w[role1 role3] }, { all_of: %w[role2 role4] }]
                            })
        expect(subject.manager_roles_exists?(agent_license_type, [1, 2, 3, 4, 5])).to be(false)
      end

      it 'returns true when one role in one_of mapping & all roles in all_of mapping exists' do
        expect(subject.manager_roles_exists?(agent_license_type, [1, 2, 4])).to be(true)
      end

      it 'returns true when all roles in one_of mapping & all roles in all_of mapping exists' do
        expect(subject.manager_roles_exists?(agent_license_type, [1, 2, 3, 4])).to be(true)
      end

      it 'returns true when required roles along with additional roles exists' do
        expect(subject.manager_roles_exists?(agent_license_type, [1, 2, 4, 5])).to be(true)
      end

      context 'multiple one_of & all_of mappings' do
        before do
          stub_roles_constant({
                                business_agent: [
                                  { one_of: %w[role1 role2] },
                                  { all_of: %w[role3] },
                                  { one_of: %w[role4 role5] },
                                  { all_of: %w[role6 role7] }
                                ]
                              })
          allow(subject).to receive(:map_manager_role_names_to_ids).with(%w[role1 role2]).and_return([1, 2])
          allow(subject).to receive(:map_manager_role_names_to_ids).with(%w[role3]).and_return([3])
          allow(subject).to receive(:map_manager_role_names_to_ids).with(%w[role4 role5]).and_return([4, 5])
          allow(subject).to receive(:map_manager_role_names_to_ids).with(%w[role6 role7]).and_return([6, 7])
        end

        it 'returns true if required roles exists' do
          expect(subject.manager_roles_exists?(agent_license_type, [1, 3, 4, 6, 7])).to be(true)
        end

        it 'returns false if some one_of roles do not exist' do
          expect(subject.manager_roles_exists?(agent_license_type, [3, 4, 6, 7])).to be(false)
        end

        it 'returns false if some all_of roles do not exist' do
          expect(subject.manager_roles_exists?(agent_license_type, [1, 2, 4, 5, 6, 7])).to be(false)
        end
      end
    end
  end

  context '::Cache' do
    subject { described_class::Cache }

    context '#manager_roles_ids_mapping' do
      before do
        allow(described_class::RolesHandler).to(
          receive(:manager_roles_ids_mapping).and_return({ 'role1' => 1, 'role2' => 2 })
        )
        subject.clear(subject::CACHE_KEYS[:manager_roles_name_to_id_mapping])
      end

      it 'returns a mapping of role names to ids' do
        expect(subject.manager_roles_ids_mapping).to eq({ 'role1' => 1, 'role2' => 2 })
      end

      it 'returns cached result' do
        subject.manager_roles_ids_mapping
        subject.manager_roles_ids_mapping
        expect(described_class::RolesHandler).to(have_received(:manager_roles_ids_mapping).once)
      end

      it 'clears the cache' do
        allow(described_class::RolesHandler).to(
          receive(:manager_roles_ids_mapping).and_return({ 'role1' => 1, 'role2' => 2 }, nil)
        )
        subject.manager_roles_ids_mapping
        subject.clear(subject::CACHE_KEYS[:manager_roles_name_to_id_mapping])
        expect(subject.manager_roles_ids_mapping).to eq(nil)
      end

      it 'raises error for invalid cache key' do
        expect { subject.clear(:invalid_key) }.to raise_error(ArgumentError, /Invalid cache key/)
      end

      it 'raises error when roles are not seeded' do
        allow(described_class::RolesHandler).to(
          receive(:manager_roles_ids_mapping).and_raise(described_class::EssentialRolesNotSeededError)
        )
        expect { subject.manager_roles_ids_mapping }.to(
          raise_error(described_class::EssentialRolesNotSeededError)
        )
      end
    end

    context '#cloud_based_agent_type' do
      # Classification: High Importance
      # Type: Happy Path
      # Scenario: Cloud-based agent type mapping
      # Impact: Core business functionality for agent type determination

      it 'returns esm_it_agent for ESM Cloud accounts' do
        allow(Account.current).to receive(:esm_cloud_type?).and_return(true)

        result = Workspaces::Managers::RolesHandler.cloud_based_agent_type(:it_agent)

        expect(result).to eq(:esm_it_agent)
      end

      it 'returns original agent type for non-ESM Cloud accounts' do
        allow(Account.current).to receive(:esm_cloud_type?).and_return(false)

        result = Workspaces::Managers::RolesHandler.cloud_based_agent_type(:it_agent)

        expect(result).to eq(:it_agent)
      end

      it 'handles string agent types' do
        allow(Account.current).to receive(:esm_cloud_type?).and_return(true)

        result = Workspaces::Managers::RolesHandler.cloud_based_agent_type('it_agent')

        expect(result).to eq(:esm_it_agent)
      end
    end

    context '#exclude_invalid_roles!' do
      # Classification: High Importance
      # Type: Edge Case
      # Scenario: Excluding invalid roles for ESM Cloud accounts
      # Impact: Core business functionality for role filtering

      it 'excludes IT supervisor role for ESM Cloud accounts' do
        allow(Account.current).to receive(:esm_cloud_type?).and_return(true)
        role_names = Set.new(['IT Supervisor', 'Workspace Admin'])

        Workspaces::Managers::RolesHandler.exclude_invalid_roles!(role_names)

        expect(role_names).not_to include('IT Supervisor')
        expect(role_names).to include('Workspace Admin')
      end

      it 'does not exclude roles for non-ESM Cloud accounts' do
        allow(Account.current).to receive(:esm_cloud_type?).and_return(false)
        role_names = Set.new(['IT Supervisor', 'Workspace Admin'])

        Workspaces::Managers::RolesHandler.exclude_invalid_roles!(role_names)

        expect(role_names).to include('IT Supervisor')
        expect(role_names).to include('Workspace Admin')
      end
    end

    context '#manager_roles_exists?' do
      # Classification: High Importance
      # Type: Edge Case
      # Scenario: ESM Cloud type logic for manager role validation
      # Impact: Core business functionality for role validation

      before do
        stub_roles_constant({
          esm_it_agent: [
            { all_of: ['B Team Supervisor', 'Workspace Admin'] }
          ],
          it_agent: [
            { all_of: ['IT Supervisor', 'Workspace Admin'] }
          ]
        })
      end

      it 'uses cloud-based agent type for ESM Cloud accounts' do
        allow(Account.current).to receive(:esm_cloud_type?).and_return(true)
        allow(Workspaces::Managers::RolesHandler).to receive(:cloud_based_agent_type).with(:it_agent).and_return(:esm_it_agent)
        allow(Workspaces::Managers::RolesHandler).to receive(:map_manager_role_names_to_ids).and_return([1, 2])

        result = Workspaces::Managers::RolesHandler.manager_roles_exists?(:it_agent, [1, 2])

        expect(Workspaces::Managers::RolesHandler).to have_received(:cloud_based_agent_type).with(:it_agent)
        expect(result).to be_truthy
      end

      it 'uses original agent type for non-ESM Cloud accounts' do
        allow(Account.current).to receive(:esm_cloud_type?).and_return(false)
        allow(Workspaces::Managers::RolesHandler).to receive(:cloud_based_agent_type).with(:it_agent).and_return(:it_agent)
        allow(Workspaces::Managers::RolesHandler).to receive(:map_manager_role_names_to_ids).and_return([1, 2])

        result = Workspaces::Managers::RolesHandler.manager_roles_exists?(:it_agent, [1, 2])

        expect(Workspaces::Managers::RolesHandler).to have_received(:cloud_based_agent_type).with(:it_agent)
        expect(result).to be_truthy
      end
    end

    context '#manager_default_roles_names' do
      # Classification: High Importance
      # Type: Edge Case
      # Scenario: ESM Cloud type logic for default role names
      # Impact: Core business functionality for role name resolution

      before do
        stub_roles_constant({
          esm_it_agent: [
            { all_of: ['B Team Supervisor', 'Workspace Admin'] }
          ],
          it_agent: [
            { all_of: ['IT Supervisor', 'Workspace Admin'] }
          ]
        })
      end

      it 'uses cloud-based agent type for ESM Cloud accounts' do
        allow(Account.current).to receive(:esm_cloud_type?).and_return(true)

        result = Workspaces::Managers::RolesHandler.manager_default_roles_names(:esm_it_agent)

        expect(result).to include('B Team Supervisor', 'Workspace Admin')
      end

      it 'uses original agent type for non-ESM Cloud accounts' do
        allow(Account.current).to receive(:esm_cloud_type?).and_return(false)

        result = Workspaces::Managers::RolesHandler.manager_default_roles_names(:it_agent)

        expect(result).to include('IT Supervisor', 'Workspace Admin')
      end
    end
  end
end
