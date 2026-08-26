# frozen_string_literal: false

require 'rails_helper'

RSpec.describe Agents::EsmAgentGroupsAndRolesSanitize do
  let(:agent) { instance_double('Agent', name: 'AgentX', license_type: Agent::LICENSE_TYPE_MAPPING.key('it').to_s) }
  let(:workspace_one) { instance_double('Workspace', display_id: 1, name: 'Workspace One') }
  let(:workspace_two) { instance_double('Workspace', display_id: 2, name: 'Workspace Two') }
  let(:only_gatekeeper_workspaces) { [workspace_one, workspace_two] }
  let(:account) { Account.current }
  let(:agent_errors) { ActiveModel::Errors.new(agent) }
  let(:test_user) { @account.technicians.last }
  let(:test_role1) { @account.roles.first }
  let(:test_role2) { @account.roles.last }


  let(:described_instance) { Class.new { include Agents::EsmAgentGroupsAndRolesSanitize }.new }

  before do
    described_instance.instance_variable_set(:@agent, agent)
    described_instance.instance_variable_set(:@workspace_ids, [1]) # Trying to unmap workspace 2
    described_instance.instance_variable_set(:@workspace_mapping, {
      "Workspace One" => 1,
      "Workspace Two" => 2
    })

    allow(agent).to receive(:only_gatekeeper_workspaces).and_return(only_gatekeeper_workspaces)
    allow(agent).to receive(:name).and_return('AgentX')
    allow(agent).to receive(:errors).and_return(agent_errors)

    allow(described_instance).to receive(:set_failed_item)
  end

  describe '#validate_workspace_ids' do
    context 'when from_import is true and agent is only gatekeeper for some workspaces' do
      it 'adds a failure and returns false' do
        result = described_instance.send(:validate_workspace_ids, {}, true)

        expect(result).to be false
        expect(described_instance).to have_received(:set_failed_item).with(
          :workspace_ids,
          "agent_import.errors.roles.restrict_unmap_workspace_agent_only_gatekeeper",
          hash_including(workspace_name: "Workspace Two", agent_name: "AgentX")
        )
      end
    end

    context 'when from_import is false' do
      it 'returns true and does not call set_failed_item' do
        result = described_instance.send(:validate_sole_ws_manager, false)
        expect(result).to eq(false)
        expect(agent.errors[:workspace_ids].first).to match(/is the only workspace manager in some restricted workspaces/)
      end
    end
  end

  describe '#load_current_agent' do
    let(:agent) { FactoryBot.build_stubbed(:agent) }
    let(:user_without_agent) { FactoryBot.build_stubbed(:user, agent: nil) }
    let(:user_with_agent) { FactoryBot.build_stubbed(:user, agent: agent) }

    before do
      described_instance.instance_variable_set(:@item, item)
    end

    context 'when an agent is passed as the item' do
      let(:item) { agent }

      it 'sets item as the agent' do
        described_instance.send(:load_current_agent)
        expect(described_instance.instance_variable_get(:@agent)).to eq(agent)
      end
    end

    context 'when user with an agent is passed as item' do
      let(:item) { user_with_agent }

      it 'sets agent in user as agent' do
        described_instance.send(:load_current_agent)
        expect(described_instance.instance_variable_get(:@agent)).to eq(agent)
      end
    end

    context 'when user without an agent is passed as item' do
      let(:item) { user_without_agent }

      it 'reloads user and sets the reloaded agent as agent' do
        reloaded_item = instance_double('Item', agent: agent)
        allow(user_without_agent).to receive(:reload).and_return(reloaded_item)

        described_instance.send(:load_current_agent)

        expect(described_instance.instance_variable_get(:@agent)).to eq(agent)
        expect(user_without_agent).to have_received(:reload)
      end
    end
  end

  describe '#validate_by_agent_role_and_group_validator' do
    context 'when `member_of` or `observer_of` is present' do
      let(:user) { FactoryBot.build_stubbed(:user) }
      let(:agent) { FactoryBot.build_stubbed(:agent, user: user) }
      let(:agent_group_validator) { instance_double('AgentGroupValidation') }
      let(:agent_role_validator) { instance_double('AgentRoleValidation') }
      let(:validatable_params) { { roles: [1001], observer_of: [1001] } }

      before do
        described_instance.instance_variable_set(:@agent, agent)
        allow(AgentRoleValidation).to receive(:new).and_return(agent_role_validator)
        allow(agent_role_validator).to receive(:valid?).and_return(true)
        allow(AgentGroupValidation).to receive(:new).and_return(agent_group_validator)
        allow(described_instance).to receive(:handle_agent_validation_errors!)
      end

      context 'when the validation is successful' do
        it 'does not call `handle_agent_validation_errors!` and returns true' do
          allow(agent_group_validator).to receive(:valid?).and_return(true)

          result = described_instance.send(:validate_by_agent_role_and_group_validator, validatable_params, false)

          expect(result).to be true
          expect(described_instance).not_to have_received(:handle_agent_validation_errors!)
        end
      end

      context 'when the role validation fails' do
        let(:role_error) { double('Error', type: nil, options: { nested_field: :workspace, message: :not_present }) }

        before do
          allow(agent_role_validator).to receive(:valid?).and_return(false)
          allow(agent_role_validator).to receive_message_chain(:errors, :where).with(:roles).and_return([role_error])
        end

        it 'calls `handle_agent_validation_errors!` with the correct metadata and returns false for import' do
          result = described_instance.send(:validate_by_agent_role_and_group_validator, validatable_params, true)

          expect(result).to be false
          expect(described_instance).to have_received(:handle_agent_validation_errors!).with(
            agent_role_validator,
            import_meta: {
              additional_info: nil,
              from_import: true,
              error_field: :roles,
              error_msg_18n_path: 'agent_import.errors.roles.workspace_not_present'
            }
          )
        end

        it 'calls `handle_agent_validation_errors!` with the correct metadata and returns false for API' do
          result = described_instance.send(:validate_by_agent_role_and_group_validator, validatable_params, false)

          expect(result).to be false
          expect(described_instance).to have_received(:handle_agent_validation_errors!).with(
            agent_role_validator,
            import_meta: {}
          )
        end
      end

      context 'when the group validation fails' do
        let(:observer_error) { double('Error', options: { message: 'invalid_observer' }) }

        before do
          allow(agent_group_validator).to receive(:valid?).and_return(false)
          allow(agent_group_validator).to receive_message_chain(:errors, :where).with(:observer_of).and_return([observer_error])
        end

        it 'calls `handle_agent_validation_errors!` with the correct metadata and returns false for import' do
          result = described_instance.send(:validate_by_agent_role_and_group_validator, validatable_params, true)

          expect(result).to be false
          expect(described_instance).to have_received(:handle_agent_validation_errors!).with(
            agent_group_validator,
            import_meta: {
              from_import: true,
              error_field: :observer_of,
              error_msg_18n_path: 'agent_import.errors.observer_of.invalid_observer'
            }
          )
        end

        it 'calls `handle_agent_validation_errors!` with the correct metadata and returns false for API' do
          result = described_instance.send(:validate_by_agent_role_and_group_validator, validatable_params, false)

          expect(result).to be false
          expect(described_instance).to have_received(:handle_agent_validation_errors!).with(
            agent_group_validator,
            import_meta: {}
          )
        end
      end
    end

    context 'when `member_of` and `observer_of` are not present' do
      let(:validatable_params) { {} }

      it 'does not call `AgentGroupValidation` and returns true' do
        result = described_instance.send(:validate_by_agent_role_and_group_validator, validatable_params, false)

        expect(result).to be true
      end
    end
  end

  describe '#validate_by_agent_role_and_group_delegator' do
    let(:current_user) { double('User') }
    let(:delegator_error) { double('Error', options: { list: '1,2', nested_field: :groups }) }
    let(:agent_role_delegator) { double('AgentWorkspaceRoleDelegator', valid?: false ) }
    let(:groups_mapping) { { 1 => 'Group A', 2 => 'Group B' } }
    let(:validatable_params) { { roles: [] } }

    before do
      described_instance.instance_variable_set(:@agent, agent)
      described_instance.instance_variable_set(:@current_user, current_user)
      described_instance.instance_variable_set(:@groups_mapping, groups_mapping)
      described_instance.instance_variable_set(:@observer_of, [1001])

      allow(AgentWorkspaceRoleDelegator).to receive(:new).and_return(agent_role_delegator)
      allow(agent_role_delegator).to receive_message_chain(:errors, :where).with(:roles).and_return([delegator_error])
      allow(described_instance).to receive(:handle_agent_validation_errors!)
    end

    context 'when delegator_error.options contains a list and nested_field is :groups' do
      it 'calls id_name_mapping and passes the mapped group names to handle_agent_validation_errors!' do
        expect(described_instance).to receive(:id_name_mapping).with(delegator_error.options).and_call_original
        described_instance.send(:validate_by_agent_role_and_group_delegator, validatable_params, true)
      end
    end
  end

  describe '#validate_by_agent_role_and_group_delegator' do
    let(:agent) { double('Agent', id: 1, name: 'Test Agent') }
    let(:current_user) { double('User') }
    let(:delegator_error) do
      double('Error', attribute: :roles, options: { list: '1,2', nested_field: :groups, message: 'invalid_roles' })
    end
    let(:agent_role_delegator) { double('AgentWorkspaceRoleDelegator', valid?: false, errors: [delegator_error]) }
    let(:groups_mapping) { { 1 => 'Group A', 2 => 'Group B' } }
    let(:validatable_params) { { roles: [] } }

    before do
      described_instance.instance_variable_set(:@agent, agent)
      described_instance.instance_variable_set(:@current_user, current_user)
      described_instance.instance_variable_set(:@groups_mapping, groups_mapping)
      described_instance.instance_variable_set(:@observer_of, [1001])

      allow(AgentWorkspaceRoleDelegator).to receive(:new).and_return(agent_role_delegator)
      allow(agent_role_delegator).to receive_message_chain(:errors, :where).with(:roles).and_return([delegator_error])
      allow(described_instance).to receive(:handle_agent_validation_errors!)
    end

    context 'when from_import is true and delegator_error.options contains a list and nested_field is :groups' do
      it 'calls id_name_mapping and passes the mapped group names to handle_agent_validation_errors!' do
        expect(described_instance).to receive(:id_name_mapping).with(delegator_error.options).and_call_original
        described_instance.send(:validate_by_agent_role_and_group_delegator, validatable_params, true)
      end
    end

    context 'when from_import is true' do
      it 'handles import-specific logic' do
        allow(described_instance).to receive(:id_name_mapping).and_return('Group A, Group B')
        expected_import_meta = {
            additional_info: "Group A, Group B",
            error_field: :roles,
            error_msg_18n_path: "agent_import.errors.roles.groups_invalid_roles",
            from_import: true
        }
        expect(described_instance).to(
          receive(:handle_agent_validation_errors!)
            .with(agent_role_delegator, import_meta: expected_import_meta)
        )
        described_instance.send(:validate_by_agent_role_and_group_delegator, validatable_params, true)
      end
    end

    context 'when from_import is false' do
      it 'does not handle import-specific logic' do
        expect(described_instance).to(
          receive(:handle_agent_validation_errors!).with(agent_role_delegator, import_meta: {})
        )
        described_instance.send(:validate_by_agent_role_and_group_delegator, validatable_params, false)
      end
    end

    context 'when error with group delegator' do

      let(:agent_group_delegator) do
        double('AgentWorkspaceGroupDelegator', valid?: false, errors: [delegator_error])
      end

      before do
        allow(agent_role_delegator).to receive(:valid?).and_return(true)
        allow(AgentWorkspaceGroupDelegator).to receive(:new).and_return(agent_group_delegator)
        allow(agent_group_delegator).to receive_message_chain(:errors, :where).with(:roles).and_return([delegator_error])
      end

      it 'calls id_name_mapping and passes the mapped group names to handle_agent_validation_errors! during import' do
        expected_import_meta = {
          additional_info: { list: '1,2' },
          error_field: :roles,
          error_msg_18n_path: "agent_import.errors.roles.groups_invalid_roles",
          from_import: true
        }
        expect(described_instance).to(
          receive(:handle_agent_validation_errors!)
            .with(agent_group_delegator, import_meta: expected_import_meta)
        )
        described_instance.send(:validate_by_agent_role_and_group_delegator, validatable_params, true)
      end

      it 'calls id_name_mapping and passes the mapped group names to handle_agent_validation_errors! in API' do
        expect(described_instance).to(
          receive(:handle_agent_validation_errors!)
            .with(agent_group_delegator, import_meta: {})
        )
        described_instance.send(:validate_by_agent_role_and_group_delegator, validatable_params, false)
      end
    end

    context 'when group delegator fails with agent_not_in_workspace and error attribute is observer_of' do
      let(:observer_only_group_error) do
        double(
          'Error',
          attribute: :observer_of,
          options: {
            message: :agent_not_in_workspace,
            nested_field: :workspaces,
            workspace_id: workspace_one.display_id
          }
        )
      end
      let(:agent_group_delegator) do
        double('AgentWorkspaceGroupDelegator', valid?: false, errors: [observer_only_group_error])
      end

      before do
        allow(agent_role_delegator).to receive(:valid?).and_return(true)
        allow(AgentWorkspaceGroupDelegator).to receive(:new).and_return(agent_group_delegator)
        described_instance.instance_variable_set(:@member_of, nil)
        described_instance.instance_variable_set(:@observer_of, [1])
        described_instance.instance_variable_set(:@workspace_mapping, { 'Workspace One' => 1, 'Workspace Two' => 2 })
      end

      it 'reports error_field as observer_of so import report shows Observer of column' do
        expected_import_meta = {
          additional_info: { param: workspace_one.display_id },
          error_field: :observer_of,
          error_msg_18n_path: 'agent_import.errors.observer_of.workspaces_agent_not_in_workspace',
          from_import: true
        }
        expect(described_instance).to(
          receive(:handle_agent_validation_errors!)
            .with(agent_group_delegator, import_meta: expected_import_meta)
        )
        described_instance.send(:validate_by_agent_role_and_group_delegator, validatable_params.merge(workspace_id: 2), true)
      end
    end
  end

  describe '#prepare_roles_for_promoting_workspace_manager' do
    let(:license_type) { :it_agent }
    let(:cached_default_role_ids) { [10, 20] }
    let(:user) { double('User') }
    let(:user_roles_relation) { double('ActiveRecord::Relation') }
    let(:workspace_one) { instance_double('Workspace', display_id: 1, name: 'Workspace One') }
    let(:scope_token) { 'entire_helpdesk' }

    let(:agent_params) do
      {
        workspace_id: workspace_one.display_id,
        roles: []
      }.with_indifferent_access
    end
    let(:workspace_id) { workspace_one.display_id }
    let(:validatable_params) { ActionController::Parameters.new({ promote_as_managers: true, roles: nil, workspace_id: workspace_one.display_id }) }

    let(:existing_roles) { [] }
    let(:agent_groups_double) { double("AgentGroups") }

    before do
      described_instance.instance_variable_set(:@agent, agent)
      described_instance.instance_variable_set(:@item, agent)
      described_instance.instance_variable_set(:@user, user)

      allow(user).to receive(:user_roles).and_return(user_roles_relation)
      allow(user_roles_relation).to receive(:where).with(workspace_id: workspace_id).and_return(existing_roles)

      stub_const('Workspaces::Managers::Base', Class.new)
      allow(Workspaces::Managers::Base).to receive(:cached_default_role_ids)
                                                    .with(license_type).and_return(cached_default_role_ids)
      allow(agent).to receive(:agent_groups).and_return(agent_groups_double)
      allow(agent_groups_double).to receive(:members_of_agent_workspace).with(1).and_return([])
      allow(agent_groups_double).to receive(:observer_of_agent_workspace).with(1).and_return([])
    end
    it 'calls when promote_as_managers is true and roles is blank' do
      allow(described_instance).to receive(:load_current_agent)
      allow(described_instance).to receive(:prepare_array_fields)
      allow(described_instance).to receive(:prepare_for_workspace_map_validation)
      allow(described_instance).to receive(:validate_by_agent_role_and_group_validator).and_return(true)
      allow(described_instance).to receive(:validate_by_agent_role_and_group_delegator).and_return(true)
      expect(described_instance).to receive(:prepare_roles_for_promoting_workspace_manager)
      described_instance.send(:validate_map_workspace_groups_and_roles_params, validatable_params, false)
    end

    context 'when user has some existing roles in the workspace' do
      let(:existing_roles) do
        [
          RoleAssignmentService::Create.new({role_hash: {role_id: 10, scope: 0, group_id: nil, workspace_id: workspace_id}, user_obj: test_user}).user_role,
        ]
      end

      it 'adds missing essential roles to param[:roles]' do
        result = described_instance.send(:prepare_roles_for_promoting_workspace_manager, agent_params)

        expected_roles = [
          { role_id: 10, assignment_scope: 'entire_helpdesk', group_id: nil, workspace_id: 1 },
          { role_id: 20, assignment_scope: 'entire_helpdesk', group_id: nil, workspace_id: 1 }
        ]
        expect(agent_params[:roles]).to match_array(expected_roles)
        expect(result).to match_array(expected_roles)
      end
    end

    context 'when user has some existing roles in the workspace with different scope' do

      let(:existing_roles) do
        [
          RoleAssignmentService::Create.new({role_hash: {role_id: 10, scope: 1, group_id: nil, workspace_id: workspace_id}, user_obj: test_user}).user_role,
        ]
      end

      it 'adds missing essential roles to param[:roles]' do
        result = described_instance.send(:prepare_roles_for_promoting_workspace_manager, agent_params)

        expected_roles = [
          { role_id: 10, assignment_scope: 'member_groups', group_id: nil, workspace_id: 1 },
          { role_id: 20, assignment_scope: 'entire_helpdesk', group_id: nil, workspace_id: 1 }
        ]

        expect(agent_params[:roles]).to match_array(expected_roles)
        expect(result).to match_array(expected_roles)
      end
    end

    context 'when user has no existing roles in the workspace' do
      let(:existing_roles) { [] }

      it 'adds all essential roles to agent_params[:roles]' do
        result = described_instance.send(:prepare_roles_for_promoting_workspace_manager, agent_params)

        expected_roles = cached_default_role_ids.map do |role_id|
          {
            role_id: role_id,
            assignment_scope: 'entire_helpdesk',
            group_id: nil,
            workspace_id: workspace_id
          }
        end

        expect(agent_params[:roles]).to match_array(expected_roles)
        expect(result).to match_array(expected_roles)
      end
    end

    context 'when workspace_id is missing' do
      let(:existing_roles) { [] }
      let(:agent_params) { { roles: [] } }

      it 'does not raise error and returns roles with nil workspace_id' do
        result = described_instance.send(:prepare_roles_for_promoting_workspace_manager, agent_params)

        expect(agent_params[:roles]).to eq([])
        expect(result).to eq([])
      end
    end

    context 'when role has assignment_scope and group_id' do

      let(:agent_params) do
        {
          workspace_id: workspace_id,
          member_of: [10, 20],
          observer_of: [30, 40]
        }
      end

      let(:existing_roles) do
        [
          RoleAssignmentService::Create.new({role_hash: {user_id: test_user.id, role_id: test_role1.id, scope: 2, group_id: 200, workspace_id: workspace_id}, user_obj: test_user}).call,
          RoleAssignmentService::Create.new({role_hash: {user_id: test_user.id, role_id: test_role2.id, scope: 0, group_id: nil, workspace_id: workspace_id}, user_obj: test_user}).call
        ]
      end

      let(:members_of_agent_workspace_relation) { double("MembersOfAgentWorkspaceRelation") }
      let(:observer_of_agent_workspace_relation) { double("ObserverOfAgentWorkspaceRelation") }

      before do
        allow(Account.current).to receive(:esm_workspace_manager?).and_return(true)

        @user = instance_double("User")
        @item = double("Agent")

        allow(@item).to receive(:license_type).and_return(:some_license_type)
        allow(@item).to receive(:agent_groups).and_return(agent_groups_double)

        allow(@user).to receive_message_chain(:user_roles, :where)
                          .with(workspace_id: workspace_id)
                          .and_return(existing_roles)

        allow(agent_groups_double).to receive(:members_of_agent_workspace).with(workspace_id)
                                                                          .and_return(members_of_agent_workspace_relation)
        allow(agent_groups_double).to receive(:observer_of_agent_workspace).with(workspace_id)
                                                                           .and_return(observer_of_agent_workspace_relation)

        allow(members_of_agent_workspace_relation).to receive(:pluck).with(:group_id).and_return([1, 3, 10])
        allow(observer_of_agent_workspace_relation).to receive(:pluck).with(:group_id).and_return([2, 4, 20])
        allow(Workspaces::Managers::Base).to receive(:cached_default_role_ids)
                                               .with(:some_license_type)
                                               .and_return([])

        described_instance.instance_variable_set(:@user, @user)
        described_instance.instance_variable_set(:@item, @item)
      end

      it 'adds group_id to roles_to_be for roles with spec_g assignment_scope and group_id present' do
        described_instance.send(:prepare_roles_for_promoting_workspace_manager, agent_params)

        role = agent_params[:roles].find { |r| r[:role_id] == test_role1.id }
        expect(role).not_to be_nil
        expect(role[:groups]).to include(200)
      end

      it 'does not add groups key for roles without group_id or different assignment_scope' do
        described_instance.send(:prepare_roles_for_promoting_workspace_manager, agent_params)

        role = agent_params[:roles].find { |r| r[:role_id] == test_role2.id }
        expect(role).not_to have_key(:groups)
      end

      it 'updates agent_params[:member_of] and [:observer_of] with unique merged values' do
        described_instance.send(:prepare_roles_for_promoting_workspace_manager, agent_params)

        expected_member_of = ([1, 3, 10] - [30, 40]) + [10, 20]
        expect(agent_params[:member_of]).to eq(expected_member_of.uniq)

        expected_observer_of = ([2, 4, 20] - [10, 20]) + [30, 40]
        expect(agent_params[:observer_of]).to eq(expected_observer_of.uniq)
      end
    end
  end
end
