# frozen_string_literal: true

require_relative '../../../spec_helper'
require_relative '../../../helpers/status_page/migrations/payloads_helper'

RSpec.describe StatusPage::Migrations::AgentCreator, type: :serviceobject do
  include StatusPage::Migrations::PayloadsHelper
  include WorkspaceHelper
  include UsersHelper

  let(:account_admin) { @account.roles.find_by(name: 'Account Admin') }
  let(:workspace_admin) { @account.roles.find_by(name: 'Workspace Admin') }
  let(:it_ops_agent) { @account.roles.find_by(name: 'IT Ops Agent') }
  let(:role_id) { it_ops_agent.id }

  let(:params) do
    {
      name: Faker::Name.name,
      email: Faker::Internet.email,
      role_id: role_id
    }
  end

  describe '#call' do
    context 'with valid data' do
      context 'when role is not present' do
        it 'creates an agent' do
          expect { described_class.call(**params) }.to change { Agent.count }.by(1)
        end

        it 'creates occasional agent' do
          agent = described_class.call(**params)
          expect(agent.occasional).to be_truthy
        end
      end

      context 'when role is present' do
        context 'for single workspace account' do
          context 'for owner role' do
            before do
              params[:role] = 'OW'
            end

            it 'creates an agent with proper roles' do
              agent = described_class.call(**params)
              user = agent.user
              account_admin_role = user.user_roles.find_by(role_id: account_admin.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
              it_ops_agent_role = user.user_roles.find_by(role_id: it_ops_agent.id, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
              # For owner role, account admin role will be added as part of account creation. Not part of this service scope
              expect(account_admin_role).not_to be_present
              expect(it_ops_agent_role).to be_present
            end

            context 'when signup fails' do
              before do
                allow_any_instance_of(UserCreateService).to receive(:call).and_return(nil)
              end

              it 'raises an exception' do
                expect { described_class.call(**params) }.to raise_error(StatusPage::Exceptions::ImportException)
              end
            end

            context 'when workspace privileges are invalid' do
              let!(:user) { add_agent(account) }

              before do
                user.workspace_privileges.destroy_all
                allow_any_instance_of(UserCreateService).to receive(:call).and_return(user)
                workspace_privilege_instance = WorkspacePrivilege.new
                allow(WorkspacePrivilege).to receive(:new).and_return(workspace_privilege_instance)
                allow(workspace_privilege_instance).to receive(:save).and_return(false)
              end

              it 'raises an exception' do
                expect { described_class.call(**params) }.to raise_error(StatusPage::Exceptions::ImportException)
              end
            end

            context 'when workspace privilege already exists' do
              let!(:user) { add_agent(@account, { user_roles_attributes: [role_id: account_admin.id] }) }

              before do
                allow_any_instance_of(UserCreateService).to receive(:call).and_return(user)
              end

              it 'assigns proper role' do
                described_class.call(**params)
                account_admin_role = user.user_roles.find_by(role_id: account_admin.id, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
                it_ops_agent_role = user.user_roles.find_by(role_id: it_ops_agent.id, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
                expect(account_admin_role).not_to be_present
                expect(it_ops_agent_role).to be_present
              end
            end
          end

          context 'for admin role' do
            before do
              params[:role] = 'AD'
            end

            it 'creates an agent with proper roles' do
              agent = described_class.call(**params)
              user = agent.user
              account_admin_role = user.user_roles.find_by(role_id: account_admin.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
              it_ops_agent_role = user.user_roles.find_by(role_id: it_ops_agent.id, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
              expect(account_admin_role).not_to be_present
              expect(it_ops_agent_role).to be_present
            end
          end

          context 'for editor role' do
            before do
              params[:role] = 'ED'
            end

            it 'creates an agent with proper roles' do
              agent = described_class.call(**params)
              user = agent.user
              account_admin_role = user.user_roles.find_by(role_id: account_admin.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
              it_ops_agent_role = user.user_roles.find_by(role_id: it_ops_agent.id, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
              expect(account_admin_role).not_to be_present
              expect(it_ops_agent_role).to be_present

            end
          end
        end

        context 'for multi workspace account' do
          let!(:new_it_ws) { create_workspaces({ template_type: Workspace::TEMPLATE_TYPE[:it] }) }

          context 'for owner role' do
            before do
              params[:role] = 'OW'
            end

            it 'creates an agent with proper roles' do
              agent = described_class.call(**params)
              user = agent.user
              gl_account_admin_role = user.user_roles.find_by(role_id: account_admin.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
              gl_workspace_admin_role = user.user_roles.find_by(role_id: workspace_admin.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
              it_workspace_admin_role = user.user_roles.find_by(role_id: workspace_admin.id, workspace_id: new_it_ws.display_id)
              it_it_ops_agent_role = user.user_roles.find_by(role_id: it_ops_agent.id, workspace_id: new_it_ws.display_id)
              expect(gl_account_admin_role).not_to be_present
              expect(gl_workspace_admin_role).not_to be_present
              expect(it_workspace_admin_role).not_to be_present
              expect(it_it_ops_agent_role).to be_present
            end
          end

          context 'for admin role' do
            before do
              params[:role] = 'AD'
            end

            it 'creates an agent with proper roles' do
              agent = described_class.call(**params)
              user = agent.user
              gl_account_admin_role = user.user_roles.find_by(role_id: account_admin.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
              gl_workspace_admin_role = user.user_roles.find_by(role_id: workspace_admin.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
              it_workspace_admin_role = user.user_roles.find_by(role_id: workspace_admin.id, workspace_id: new_it_ws.display_id)
              it_it_ops_agent_role = user.user_roles.find_by(role_id: it_ops_agent.id, workspace_id: new_it_ws.display_id)
              expect(gl_account_admin_role).not_to be_present
              expect(gl_workspace_admin_role).not_to be_present
              expect(it_workspace_admin_role).not_to be_present
              expect(it_it_ops_agent_role).to be_present
            end
          end

          context 'for editor role' do
            before do
              params[:role] = 'ED'
            end

            it 'creates an agent with proper roles' do
              agent = described_class.call(**params)
              user = agent.user
              gl_account_admin_role = user.user_roles.find_by(role_id: account_admin.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
              gl_workspace_admin_role = user.user_roles.find_by(role_id: workspace_admin.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
              it_workspace_admin_role = user.user_roles.find_by(role_id: workspace_admin.id, workspace_id: new_it_ws.display_id)
              it_it_ops_agent_role = user.user_roles.find_by(role_id: it_ops_agent.id, workspace_id: new_it_ws.display_id)
              expect(gl_account_admin_role).not_to be_present
              expect(gl_workspace_admin_role).not_to be_present
              expect(it_workspace_admin_role).not_to be_present
              expect(it_it_ops_agent_role).to be_present
            end
          end
        end
      end
    end
  end
end
