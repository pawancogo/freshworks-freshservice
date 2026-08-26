# frozen_string_literal: true

require 'spec_helper'

RSpec.describe AgentWorkspaceRoleDelegator do
  include RolesHelper
  include ClientHelper
  include GroupHelper
  include WorkspaceHelper
  let(:admin_role) { create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:admin_tasks], role_type: Role::ROLE_TYPES[:admin]) }
  let(:data_role) { create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:manage_tickets], role_type: Role::ROLE_TYPES[:data])  }
  let(:assignment_scope) { 'entire_helpdesk' }
  let(:spec_groups_scope) { 'specified_groups' }
  let(:test_agent) { add_test_agent(@account) }
  let(:global_workspace_id) { Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
  let(:primary_workspace_id) { Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }

  context 'for ITSM account' do
    context 'with valid params' do
      context 'for admin role' do
        let(:role_hash) do
          {
             role_id: admin_role.id,
             assignment_scope: assignment_scope,
             workspace_id: global_workspace_id
          }
        end

        it 'is successful' do
          record = {
            roles: [role_hash],
            workspace_id: global_workspace_id
          }
          expect(described_class.new(record, test_agent.agent, @agent)).to be_valid
        end
      end

      context 'for data role' do
        let(:role_hash) do
          {
             role_id: data_role.id,
             assignment_scope: assignment_scope,
             workspace_id: primary_workspace_id
          }
        end

        it 'is successful' do
          record = {
            roles: [role_hash],
            workspace_id: primary_workspace_id
          }
          expect(described_class.new(record, test_agent.agent, @agent)).to be_valid
        end
      end
    end

    context 'with invalid params' do
      context 'when data role has global ws' do
        let(:role_hash) do
          {
             role_id: data_role.id,
             assignment_scope: assignment_scope,
             workspace_id: global_workspace_id
          }
        end

        it 'returns error' do
          record = {
            roles: [role_hash],
            workspace_id: global_workspace_id
          }
          delegator = described_class.new(record, test_agent.agent, @agent)
          expect(delegator).not_to be_valid
          error = delegator.errors.where(:roles, :invalid).first
          expect(error).not_to be_nil
          expect(error.options).to include({ message: :data_role_in_account_level_scope, nested_field: :workspace_id })
        end
      end

      context 'when group does not exist' do
        let(:role_hash) do
          {
            role_id: data_role.id,
            assignment_scope: spec_groups_scope,
            groups: [Faker::Number.number],
            workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]
          }
        end
        let(:record) do
          { member_of: [Faker::Number.number], roles: [role_hash], workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }
        end

        it 'should throw error' do
          delegator = described_class.new(record, test_agent.agent, @agent)
          expect(delegator).not_to be_valid
          error = delegator.errors.where(:roles, :invalid).first
          expect(error).not_to be_nil
          expect(error.options).to include({ message: :invalid_list, nested_field: :groups })
        end
      end
    end

    context 'when msp_client_acl flag is on' do
      before do
        allow_any_instance_of(Account).to receive(:msp_client_acl?).and_return(true)
      end

      context 'validate restricted workspaces' do
        let(:restricted_workspace) { create_workspaces(primary: false, name: Faker::Name.name) }
        let!(:agent_role) { create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:manage_agents])  }
        let(:workspace2) { create_workspaces(primary: false, name: Faker::Name.name) }
        let(:role_hash) do
          {
            role_id: agent_role.id,
            assignment_scope: assignment_scope,
            workspace_ids: [restricted_workspace.display_id]
          }
        end
        let(:record) do
          {
            roles: [role_hash]
          }
        end

        before do
          restricted_workspace.restricted = true
          restricted_workspace.save
        end

        context 'when agent has restricted privilege' do
          before do
            allow(@agent).to(receive(:privilege?).with(:manage_agents, nil, options: { workspace_id: restricted_workspace.display_id }).and_return(true))
          end

          it 'should be successful' do
            delegator = described_class.new(record, test_agent.agent, @agent)
            expect(delegator).to be_valid
          end
        end

        context 'when agent does not have restricted privilege' do
          it 'should throw error' do
            delegator = described_class.new(record, test_agent.agent, @agent)
            expect(delegator).not_to be_valid
            error = delegator.errors.where(:roles, :invalid).first
            expect(error).not_to be_nil
            expect(error.options).to include({ message: :restricted_workspaces })
          end
        end
      end

      context 'when data role has global ws' do
        let(:role_hash) do
          {
            role_id: data_role.id,
            assignment_scope: assignment_scope,
            workspace_ids: [global_workspace_id]
          }
        end
        let(:record) do
          { roles: [role_hash] }
        end

        it 'returns error' do
          delegator = described_class.new(record, test_agent.agent, @agent)
          expect(delegator).not_to be_valid
          error = delegator.errors.where(:roles, :invalid).first
          expect(error).not_to be_nil
          expect(error.options).to include({ message: :data_role_in_account_level_scope, nested_field: :workspace_id })
        end
      end

      context 'when data role has local ws' do
        let(:role_hash) do
          {
            role_id: data_role.id,
            assignment_scope: assignment_scope,
            workspace_ids: [primary_workspace_id]
          }
        end
        let(:record) do
          { roles: [role_hash] }
        end

        it 'returns error' do
          delegator = described_class.new(record, test_agent.agent, @agent)
          expect(delegator).to be_valid
        end
      end

      context 'when role does not exist' do
        let(:role_hash) do
          {
            role_id: Faker::Number.number,
            assignment_scope: assignment_scope,
            workspace_ids: [global_workspace_id]
          }
        end
        let(:record) do
          { roles: [role_hash] }
        end

        it 'returns error' do
          delegator = described_class.new(record, test_agent.agent, @agent)
          expect(delegator).not_to be_valid
          error = delegator.errors.where(:roles, :invalid).first
          expect(error).not_to be_nil
          expect(error.options).to include({ message: :invalid_list, nested_field: :role_id })
        end
      end

      context 'when business agent in non-it workspace' do
        let(:hr_workspace) { create_workspaces(template_type: Workspace::TEMPLATE_TYPE[:hr], primary: true) }
        let(:business_agent) { add_test_agent(@account, { license_type: Agent.license_types['business_agent'] }) }
        let(:role_hash) do
          {
            role_id: admin_role.id,
            assignment_scope: assignment_scope,
            workspace_ids: [hr_workspace.display_id]
          }
        end
        let(:record) do
          { roles: [role_hash], workspace_id: hr_workspace.display_id }
        end

        before do
          allow(Workspace).to receive(:single_workspace_mode).and_return(true)
        end

        it 'returns false when business agent has admin role in non-it workspace' do
          delegator = described_class.new(record, business_agent.agent, @agent)
          expect(delegator).not_to be_valid
          error = delegator.errors.where(:roles, :invalid).first
          expect(error).not_to be_nil
          expect(error.options).to include({ message: :ba_in_non_it_single_workspace_role, nested_field: :role_id })
        end

        context 'when business agent has data role in non-it workspace' do
          let(:role_hash) do
            {
              role_id: data_role.id,
              assignment_scope: assignment_scope,
              workspace_ids: [hr_workspace.display_id]
            }
          end

          it 'should be successful' do
            delegator = described_class.new(record, business_agent.agent, @agent)
            expect(delegator).to be_valid
          end
        end
      end
    end
  end

  context 'for MSP account', account_mode: :msp do
    context 'when msp_client_acl flag is off' do
      context 'with valid params' do
        context 'for admin role' do
          let(:role_hash) do
            {
               role_id: admin_role.id,
               assignment_scope: assignment_scope,
               workspace_id: global_workspace_id
            }
          end

          it 'is successful' do
            record = {
              roles: [role_hash],
              workspace_id: global_workspace_id
            }
            expect(described_class.new(record, test_agent.agent, @agent)).to be_valid
          end
        end

        context 'for data role' do
          let(:role_hash) do
            {
               role_id: data_role.id,
               assignment_scope: assignment_scope,
               workspace_id: global_workspace_id
            }
          end

          it 'is successful' do
            record = {
              roles: [role_hash],
              workspace_id: global_workspace_id
            }
            expect(described_class.new(record, test_agent.agent, @agent)).to be_valid
          end
        end

        context 'without explicit ws id in role hash' do
          let(:role_hash) do
            {
               role_id: data_role.id,
               assignment_scope: assignment_scope
            }
          end

          it 'is successful' do
            record = {
              roles: [role_hash],
              workspace_id: global_workspace_id
            }
            expect(described_class.new(record, test_agent.agent, @agent)).to be_valid
          end
        end
      end

      context 'with invalid params' do
        context 'when data role has local ws' do
          let(:role_hash) do
            {
               role_id: data_role.id,
               assignment_scope: assignment_scope,
               workspace_id: primary_workspace_id
            }
          end

          it 'returns error' do
            record = {
              roles: [role_hash],
              workspace_id: primary_workspace_id
            }
            delegator = described_class.new(record, test_agent.agent, @agent)
            expect(delegator).not_to be_valid
            error = delegator.errors.where(:roles, :invalid).first
            expect(error).not_to be_nil
            expect(error.options).to include({ message: :data_role_in_non_global_ws, nested_field: :workspace_id })
          end
        end

        context 'without explicit ws id in role hash' do
          let(:role_hash) do
            {
              role_id: data_role.id,
              assignment_scope: assignment_scope
            }
          end

          it 'is successful' do
            record = {
              roles: [role_hash],
              workspace_id: global_workspace_id
            }
            expect(described_class.new(record, test_agent.agent, @agent)).to be_valid
          end
        end

        context 'when admin role has local ws' do
          let(:role_hash) do
            {
               role_id: admin_role.id,
               assignment_scope: assignment_scope,
               workspace_id: primary_workspace_id
            }
          end

          it 'returns error' do
            record = {
              roles: [role_hash],
              workspace_id: primary_workspace_id
            }
            delegator = described_class.new(record, test_agent.agent, @agent)
            expect(delegator).not_to be_valid
            error = delegator.errors.where(:roles, :invalid).first
            expect(error).not_to be_nil
            expect(error.options).to include({ message: :admin_role_in_non_global_ws, nested_field: :workspace_id })
          end
        end

        context 'when admin role has non global scope' do
          let(:group1) { create_group(@account, {name: Faker::Name.name}) }
          let(:role_hash) do
            {
              role_id: admin_role.id,
              assignment_scope: spec_groups_scope,
              groups: [group1.id]
            }
          end
          let(:record) do
            {
              roles: [role_hash],
              workspace_id: primary_workspace_id
            }
          end

          it 'returns error' do
            delegator = described_class.new(record, test_agent.agent, @agent)
            expect(delegator).not_to be_valid
            error = delegator.errors.where(:roles, :invalid).first
            expect(error).not_to be_nil
            expect(error.options).to include({ message: :admin_role_in_non_global_scope, list: "#{admin_role.id}", nested_field: :role_id })
          end
        end

        context 'when workspace id does not exist' do
          let(:role_hash) do
            {
              role_id: data_role.id,
              assignment_scope: assignment_scope,
            }
          end

          let(:record) do
            {
              roles: [role_hash],
              workspace_id: Faker::Number.number
            }
          end

          it 'returns error' do
            delegator = described_class.new(record, test_agent.agent, @agent)
            expect(delegator).not_to be_valid
            error = delegator.errors.where(:roles, :invalid).first
            expect(error).not_to be_nil
            expect(error.options).to include({ message: :workspace_not_present })
          end
        end

        context 'when copilot_validations fails' do
          let(:copilot_role) { create_role(name: 'Copilot', privilege_list: [:freddy_co_pilot], role_type: Role::ROLE_TYPES[:data]) }
          let(:role_hash) do
            {
              role_id: copilot_role.id,
              assignment_scope: 'entire_helpdesk'
            }
          end
          let(:record) do
            { roles: [role_hash], workspace_id: global_workspace_id }
          end

          before do
            allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
            allow_any_instance_of(Account).to receive(:available_co_pilot_count).and_return(0)
          end

          it 'returns false when copilot license is breached' do
            delegator = described_class.new(record, test_agent.agent, @agent)
            expect(delegator).not_to be_valid
            error = delegator.errors.where(:roles, :invalid).first
            expect(error).not_to be_nil
            expect(error.options).to include({ message: :copilot_license_breached, nested_field: :role_id })
          end
        end
      end
    end

    context 'when msp client acl flag is on' do
      before do
        allow_any_instance_of(Account).to receive(:msp_client_acl?).and_return(true)
      end

      context 'when workspace id does not exist' do
        let(:role_hash) do
          {
            role_id: data_role.id,
            assignment_scope: assignment_scope,
            workspace_ids: [Faker::Number.number]
          }
        end

        let(:record) do
          {
            roles: [role_hash]
          }
        end

        it 'returns error' do
          delegator = described_class.new(record, test_agent.agent, @agent)
          expect(delegator).not_to be_valid
          error = delegator.errors.where(:roles, :invalid).first
          expect(error).not_to be_nil
          expect(error.options).to include({ message: :workspaces_not_present })
        end
      end

      context 'validate workspace mappings' do
        let(:workspace1) { create_client }
        let(:workspace2) { create_client }
        let(:role_hash) do
          {
            role_id: data_role.id,
            assignment_scope: assignment_scope,
            workspace_ids: [workspace1.display_id]
          }
        end
        let(:record) do
          {
            roles: [role_hash]
          }
        end

        context 'when agent is part of the workspace' do
          let(:agent_with_access) { add_test_agent(@account, { role: data_role.id, user_roles_attributes: [{ role_id: data_role.id, workspace_id: workspace1.display_id }] }) }

          it 'should be successful' do
            expect(described_class.new(record, agent_with_access.agent, @agent)).to be_valid
          end
        end

        context 'when agent is not part of the workspace' do
          let(:agent_without_access) { add_test_agent(@account, { role: data_role.id, user_roles_attributes: [{ role_id: data_role.id, workspace_id: workspace2.display_id }] }) }

          it 'should throw error' do
            delegator = described_class.new(record, agent_without_access.agent, @agent)
            expect(delegator).not_to be_valid
            error = delegator.errors.where(:roles, :invalid).first
            expect(error).not_to be_nil
            expect(error.options).to include({ message: :agent_not_in_workspaces })
          end
        end
      end

      context 'validate role presence' do
        let(:role_hash) do
          {
            role_id: Faker::Number.number,
            assignment_scope: assignment_scope,
            workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]
          }
        end
        let(:record) do
          {
            roles: [role_hash]
          }
        end

        it 'should return error when given role id does not exist' do
          delegator = described_class.new(record, test_agent.agent, @agent)
          expect(delegator).not_to be_valid
          error = delegator.errors.where(:roles, :invalid).first
          expect(error).not_to be_nil
          expect(error.options).to include({ message: :invalid_list, nested_field: :role_id })
        end
      end

      context 'validate scopes' do
        let(:role_hash) do
          {
            role_id: admin_role.id,
            assignment_scope: spec_groups_scope,
            workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]
          }
        end
        let(:record) do
          {
            roles: [role_hash]
          }
        end

        it 'should throw error if admin role is not assigned to entire helpdesk scope' do
          delegator = described_class.new(record, test_agent.agent, @agent)
          expect(delegator).not_to be_valid
          error = delegator.errors.where(:roles, :invalid).first
          expect(error).not_to be_nil
          expect(error.options).to include({ message: :admin_role_in_non_global_scope, nested_field: :role_id })
        end
      end

      context 'when validate_business_agent_restrictions fails' do
        let(:business_agent) { add_test_agent(@account, { license_type: Agent.license_types['business_agent'] }) }
        let(:role_hash) do
          {
            role_id: admin_role.id,
            assignment_scope: 'entire_helpdesk',
            workspace_ids: [primary_workspace_id]
          }
        end
        let(:record) do
          { roles: [role_hash] }
        end

        it 'returns false when business agent has admin role in IT workspace' do
          delegator = described_class.new(record, business_agent.agent, @agent)
          expect(delegator).not_to be_valid
          error = delegator.errors.where(:roles, :invalid).first
          expect(error).not_to be_nil
          expect(error.options).to include({ message: :ba_in_it_workspace_for_admin_role, nested_field: :role_id })
        end
      end

      context 'validate copilot requirements' do
        let(:copilot_role) { create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: [:freddy_co_pilot], role_type: Role::ROLE_TYPES[:data]) }

        before do
          allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
        end

        context 'when copilot addon is enabled' do
          context 'and user has no copilot abilities' do
            let(:role_hash) do
              {
                role_id: copilot_role.id,
                assignment_scope: assignment_scope,
                workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]
              }
            end
            let(:record) { { roles: [role_hash] } }

            before do
              allow(Account.current).to receive(:available_co_pilot_count).and_return(0)
            end

            it 'should throw error when no copilot licenses available' do
              delegator = described_class.new(record, test_agent.agent, @agent)
              expect(delegator).not_to be_valid
              error = delegator.errors.where(:roles, :invalid).first
              expect(error).not_to be_nil
              expect(error.options).to include({ message: :copilot_license_breached, nested_field: :role_id })
            end

            it 'should be successful when copilot licenses are available' do
              allow(Account.current).to receive(:available_co_pilot_count).and_return(1)
              expect(described_class.new(record, test_agent.agent, @agent)).to be_valid
            end
          end

          context 'and role does not have copilot abilities' do
            let(:role_hash) do
              {
                role_id: data_role.id,
                assignment_scope: assignment_scope,
                workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]
              }
            end
            let(:record) { { roles: [role_hash] } }

            it 'should skip copilot validation' do
              expect(described_class.new(record, test_agent.agent, @agent)).to be_valid
            end
          end

          context 'and agent has copilot abilities' do
            let(:agent_with_copilot_access) { add_test_agent(@account, { role: copilot_role.id, user_roles_attributes: [{ role_id: copilot_role.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }] }) }
            let(:role_hash) do
              {
                role_id: copilot_role.id,
                assignment_scope: assignment_scope,
                workspace_ids: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
              }
            end
            let(:record) { { roles: [role_hash] } }

            before do
              allow(Account.current).to receive(:available_co_pilot_count).and_return(0)
            end

            it 'should not skip copilot validation when agent does not have copilot role' do
              delegator = described_class.new(record, agent_with_copilot_access.agent, @agent)
              expect(delegator).to be_valid
            end
          end

          context 'and copilot_validations fails in multi-ws mode' do
            let(:role_hash) do
              {
                role_id: copilot_role.id,
                assignment_scope: 'entire_helpdesk',
                workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]
              }
            end
            let(:record) do
              { roles: [role_hash] }
            end

            before do
              allow(Account.current).to receive(:available_co_pilot_count).and_return(0)
            end

            it 'returns false when copilot license is breached in multi-ws mode' do
              delegator = described_class.new(record, test_agent.agent, @agent)
              expect(delegator).not_to be_valid
              error = delegator.errors.where(:roles, :invalid).first
              expect(error).not_to be_nil
              expect(error.options).to include({ message: :copilot_license_breached, nested_field: :role_id })
            end
          end
        end

        context 'when copilot addon is disabled' do
          let(:agent_with_copilot_access) { add_test_agent(@account, { role: copilot_role.id, user_roles_attributes: [{ role_id: copilot_role.id, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }] }) }

          before do
            allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(false)
          end

          let(:role_hash) do
            {
              role_id: copilot_role.id,
              assignment_scope: assignment_scope,
              workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]
            }
          end
          let(:record) { { roles: [role_hash] } }

          it 'should skip copilot validation' do
            expect(described_class.new(record, test_agent.agent, @agent)).to be_valid
          end

          it 'should skip copilot validation for agent having copilot role' do
            expect(described_class.new(record, agent_with_copilot_access.agent, @agent)).to be_valid
          end
        end
      end

      context 'validate group mappings' do
        context 'when given group does not exist' do
          let(:role_hash) do
            {
              role_id: data_role.id,
              assignment_scope: spec_groups_scope,
              groups: [Faker::Number.number, Faker::Number.number],
              workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]
            }
          end
          let(:record) do
            {
              roles: [role_hash]
            }
          end

          it 'should throw error' do
            delegator = described_class.new(record, test_agent.agent, @agent)
            expect(delegator).not_to be_valid
            error = delegator.errors.where(:roles, :invalid).first
            expect(error).not_to be_nil
            expect(error.options).to include({ message: :invalid_list, nested_field: :groups })
          end
        end

        context 'with agent group mappings' do
          let(:group1) { create_group(@account, {name: Faker::Name.name}) }
          let(:role_hash) do
            {
              role_id: data_role.id,
              assignment_scope: spec_groups_scope,
              groups: [group1.id],
              workspace_ids: [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]
            }
          end
          let(:record) do
            {
              roles: [role_hash]
            }
          end

          context 'when agent is not part of the given group' do
            let(:agent_without_group_access) { add_test_agent(@account, { role: data_role.id, user_roles_attributes: [{ role_id: data_role.id, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }] }) }

            it 'should throw error' do
              delegator = described_class.new(record, agent_without_group_access.agent, @agent)
              expect(delegator).not_to be_valid
              error = delegator.errors.where(:roles, :invalid).first
              expect(error).not_to be_nil
              expect(error.options).to include({ message: :agent_not_in_group, nested_field: :groups })
            end
          end
        end
      end
    end
  end

  context '#validate_roles_for_only_ws_manager' do
    let(:workspace) { FactoryBot.build_stubbed(:workspace,  restricted: true, display_id: 5) }
    let(:user) { FactoryBot.build_stubbed(:user) }
    let(:agent) { FactoryBot.build_stubbed(:agent, license_type: :it_agent) }
    let(:roles) do
      [
        { role_id: 1, assignment_scope: 'entire_helpdesk' },
        { role_id: 2, assignment_scope: 'entire_helpdesk' }
      ]
    end
    let(:ws_role_params) { { roles: roles, workspace_id: workspace.display_id } }
    let(:delegator) { described_class.new(ws_role_params, agent, user) }

    before do
      delegator.instance_variable_set(:@workspace, workspace)
      allow(agent).to receive(:only_gatekeeper_workspaces).and_return([workspace])
      stub_const('Workspaces::Managers::RolesHandler::WORKSPACE_MANAGER_ROLES', {
        it_agent: [{ one_of: %w(role1 role3), default: 'role1' }, { all_of: ['role2'] }]
      })
      allow(Workspaces::Managers::Cache).to(
        receive(:manager_roles_ids_mapping).and_return({ 'role1' => 1, 'role2' => 2, 'role3' => 3 })
      )
    end

    it 'skips validation for unrestricted workspaces' do
      allow(workspace).to receive(:restricted?).and_return(false)
      expect(Workspaces::Managers::Base).not_to receive(:can_be_a_manager?)
      delegator.send(:validate_roles_for_only_ws_manager)
      expect(delegator.errors).to be_empty
    end

    it 'skips validation for restricted workspaces when agent is not an only_gatekeeper' do
      allow(workspace).to receive(:restricted?).and_return(true)
      allow(agent).to receive(:only_gatekeeper_workspaces).and_return([])
      expect(Workspaces::Managers::Base).not_to receive(:can_be_a_manager?)
      delegator.send(:validate_roles_for_only_ws_manager)
      expect(delegator.errors).to be_empty
    end

    context 'when agent is only gatekeeper in restricted workspace' do
      before do
        allow(workspace).to receive(:restricted?).and_return(true)
      end

      it 'does not add errors when all essential roles are present' do
        delegator.send(:validate_roles_for_only_ws_manager)
        expect(delegator.errors).to be_empty
      end

      context 'when essential roles are present in any scope' do
        let(:roles) do
          [{ role_id: 1, assignment_scope: 'member_groups' }, { role_id: 2, assignment_scope: 'member_groups' }]
        end

        it 'does not adds errors' do
          delegator.send(:validate_roles_for_only_ws_manager)
          expect(delegator.errors).to be_empty
        end
      end

      context 'when essential roles are present along with additional roles' do
        let(:roles) do
          role_ids = [1, 2, 3]
          role_ids.map { |id| { role_id: id, assignment_scope: 'entire_helpdesk' } }
        end

        it 'does not adds errors' do
          delegator.send(:validate_roles_for_only_ws_manager)
          expect(delegator.errors).to be_empty
        end
      end

      context 'when some essential roles are missing' do
        let(:roles) { [{ role_id: 1, assignment_scope: 'entire_helpdesk' }] }

        it 'adds errors' do
          delegator.send(:validate_roles_for_only_ws_manager)
          error_message = I18n.t('errors.messages.remove_roles_from_only_workspace_manager', agent_name: agent.name, workspace_name: workspace.name)
          expect(delegator.errors[:roles]).to include(error_message)
        end
      end
    end
  end

  context '#validate_multi_ws_roles_for_only_ws_manager' do
    let(:workspace1) { FactoryBot.build_stubbed(:workspace, restricted: true, display_id: 5) }
    let(:workspace2) { FactoryBot.build_stubbed(:workspace, restricted: true, display_id: 6) }
    let(:user) { FactoryBot.build_stubbed(:user) }
    let(:agent) { FactoryBot.build_stubbed(:agent, license_type: :it_agent) }
    let(:roles) do
      [
        { role_id: 1, assignment_scope: 'entire_helpdesk', workspace_ids: [workspace1.display_id] },
        { role_id: 2, assignment_scope: 'entire_helpdesk', workspace_ids: [workspace1.display_id] }
      ]
    end
    let(:ws_role_params) { { roles: roles } }
    let(:delegator) { described_class.new(ws_role_params, agent, user) }

    before do
      allow_any_instance_of(Account).to receive(:msp_client_acl?).and_return(true)
      delegator.instance_variable_set(:@workspaces, [workspace1, workspace2])
      allow(agent).to receive(:only_gatekeeper_workspaces).and_return([workspace1])
      stub_const('Workspaces::Managers::RolesHandler::WORKSPACE_MANAGER_ROLES', {
        it_agent: [{ one_of: %w(role1 role3), default: 'role1' }, { all_of: ['role2'] }]
      })
      allow(Workspaces::Managers::Cache).to(
        receive(:manager_roles_ids_mapping).and_return({ 'role1' => 1, 'role2' => 2, 'role3' => 3 })
      )
    end

    it 'skips validation for unrestricted workspaces' do
      allow(workspace1).to receive(:restricted?).and_return(false)
      allow(workspace2).to receive(:restricted?).and_return(false)
      expect(Workspaces::Managers::Base).not_to receive(:can_be_a_manager?)
      delegator.send(:validate_multi_ws_roles_for_only_ws_manager)
      expect(delegator.errors).to be_empty
    end

    it 'skips validation for restricted workspaces when agent is not an only_gatekeeper' do
      allow(workspace1).to receive(:restricted?).and_return(true)
      allow(workspace2).to receive(:restricted?).and_return(true)
      allow(agent).to receive(:only_gatekeeper_workspaces).and_return([])
      expect(Workspaces::Managers::Base).not_to receive(:can_be_a_manager?)
      delegator.send(:validate_multi_ws_roles_for_only_ws_manager)
      expect(delegator.errors).to be_empty
    end

    context 'when agent is only gatekeeper in restricted workspace' do
      before do
        allow(workspace1).to receive(:restricted?).and_return(true)
        allow(workspace2).to receive(:restricted?).and_return(true)
      end

      it 'does not add errors when all essential roles are present' do
        delegator.send(:validate_multi_ws_roles_for_only_ws_manager)
        expect(delegator.errors).to be_empty
      end

      context 'when some essential roles are missing' do
        let(:roles) { [{ role_id: 1, assignment_scope: 'entire_helpdesk', workspace_ids: [workspace1.display_id] }] }

        it 'adds errors' do
          delegator.send(:validate_multi_ws_roles_for_only_ws_manager)
          error_message = I18n.t('errors.messages.remove_roles_from_only_workspace_manager', agent_name: agent.name, workspace_name: [workspace1.name])
          expect(delegator.errors[:roles]).to include(error_message)
        end
      end
    end
  end

  context '#validate_common_role_attributes — Executive Insights plan restriction' do
    let(:ei_role) do
      create_role(
        name: Itil::RolesConstants::EXECUTIVE_INSIGHTS_ROLE_NAME,
        privilege_list: Itil::RolesConstants::EXECUTIVE_INSIGHTS,
        role_type: Role::ROLE_TYPES[:data]
      ).tap { |r| r.update_columns(default: true) }
    end

    let(:record) do
      {
        roles: [{ role_id: ei_role.id, assignment_scope: 'entire_helpdesk' }],
        workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
      }
    end

    context 'when the Enterprise plan feature is enabled' do
      before { @account.enable_er_executive_role! }
      after  { @account.clear_er_executive_role! }

      it 'is valid and does not add a plan error' do
        delegator = described_class.new(record, test_agent.agent, @agent)
        expect(delegator).to be_valid
        expect(delegator.errors[:roles]).to be_empty
      end
    end

    context 'when the Enterprise plan feature is disabled' do
      before do
        allow(SidekiqWorker).to receive(:enqueue)
        @account.clear_er_executive_role!
        # Delegator validation skips the enterprise error if either the temp flag OR the
        # persisted Account feature is present — clear both so this example is deterministic.
        if @account.features_included?(:executive_insights_role)
          @account.features.executive_insights_role.destroy
          @account.clear_account_features_cache
        end
      end

      it 'is invalid and reports executive_insights_role_requires_enterprise' do
        delegator = described_class.new(record, test_agent.agent, @agent)
        expect(delegator).not_to be_valid
        error = delegator.errors.where(:roles, :invalid).first
        expect(error.options[:message]).to eq(:executive_insights_role_requires_enterprise)
        expect(error.options[:nested_field]).to eq(:role_id)
      end

      it 'does not raise the plan error for a different data role' do
        other_role = create_role(
          name: Faker::Lorem.unique.word,
          privilege_list: [:manage_tickets],
          role_type: Role::ROLE_TYPES[:data]
        )
        record_with_other = {
          roles: [{ role_id: other_role.id, assignment_scope: 'entire_helpdesk' }],
          workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
        }
        delegator = described_class.new(record_with_other, test_agent.agent, @agent)
        error_messages = delegator.errors.where(:roles, :invalid).map { |e| e.options[:message] }
        expect(error_messages).not_to include(:executive_insights_role_requires_enterprise)
      end
    end
  end
end
