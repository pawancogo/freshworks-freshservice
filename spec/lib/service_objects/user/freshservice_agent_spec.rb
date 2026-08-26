# frozen_string_literal: true
require 'rails_helper'

RSpec.describe ServiceObjects::User::FreshserviceAgent, type: :service do

  let(:params) { { "account_id" => account.id, "email" => email } }
  let(:email) { "test@freshworks.com" }
  let(:service) { described_class.new(params) }
  let(:freshworks_support) { double('FreshworksSupport', active?: true) }

  before do

    account = @account.make_current
    allow(::Account).to receive(:fetch_by_id).and_return(account)
    @agent_user = @account.users.create(name: Faker::Name.name, email: Faker::Internet.email, helpdesk_agent: true)
    @user = @account.users.create(name: Faker::Name.name, email: Faker::Internet.email)

  end
  describe '#initialize' do
    context 'when account_id is missing' do
      let(:params) { { "email" => email } }
      it 'returns an error message' do
        expect { service.call }.to raise_error(ArgumentError, 'Account ID is missing in request.')
      end
    end

    context 'when email is missing' do
      let(:params) { { "account_id" => account.id } }
      it 'returns an error message' do
        expect { service.call }.to raise_error(ArgumentError, 'Email is missing in request.')
      end
    end
  end

  describe '#call' do
    before do
      allow(account).to receive(:make_current)
      allow(account).to receive(:reset_current_account)
      allow(::User).to receive(:reset_current_user)
      allow(account).to receive(:er_fw_support_mode?).and_return(true)
      allow(account).to receive(:freshworks_support).and_return(freshworks_support)
      allow(account).to receive(:full_time_fs_support_agents).and_return(double(count: 5))
    end

    context 'when feature is not enabled' do
      before { allow(account).to receive(:er_fw_support_mode?).and_return(false) }

      it 'returns an error message' do
        expect(Rails.logger).to receive(:error).with(/Freshservice Agent feature is not enabled for this account./)
        expect(service.call).to eq({ status: 'error', message: "Exception while creating freshservice support agent.=> Freshservice Agent feature is not enabled for this account." })

      end
    end

    context 'when configuration is not active' do
      let(:freshworks_support) { double('FreshworksSupport', active?: false) }
      it 'returns an error message' do
        expect(Rails.logger).to receive(:error).with(/Freshworks support configuration is not active for this account./)
        expect(service.call).to eq({ status: 'error', message: "Exception while creating freshservice support agent.=> Freshworks support configuration is not active for this account." })
      end
    end

    context 'when email domain is invalid' do
      let(:email) { "test@example.com" }
      it 'returns an error message' do
        expect(Rails.logger).to receive(:error).with(/Email must belong to the @freshworks.com domain./)
        expect(service.call).to eq({ status: 'error', message: "Exception while creating freshservice support agent.=> Email must belong to the @freshworks.com domain." })
      end
    end

    context 'when support agent limit is exceeded' do
      before { allow(account).to receive(:full_time_fs_support_agents).and_return(double(count: 50)) }

      it 'returns an error message' do
        expect(Rails.logger).to receive(:error).with(/Cannot create more than 50 support agents for this account./)
        expect(service.call).to eq({ status: 'error', message: "Exception while creating freshservice support agent.=> Cannot create more than 50 support agents for this account." })
      end
    end

    context 'when user is an existing agent' do

      before do
        allow(service).to receive(:fetch_user).and_return(@agent_user)
      end

      it 'returns an error message' do
        allow(service).to receive(:fetch_user).with(email).and_return(@agent_user)
        expect(Rails.logger).to receive(:error).with(/User with email #{email} already exists./)
        expect(service.call).to eq({ status: 'error', message: "Exception while creating freshservice support agent.=> User with email #{email} already exists." })
      end
    end

    context 'when user creation succeeds' do
      before do
        allow(service).to receive(:fetch_user).and_return(nil)
        allow(service).to receive(:create_agent_type_and_make_agent).and_return(true)
        allow(service).to receive(:create_user_roles).and_return([1, 2])
        allow(service).to receive(:map_workspace)
        allow(service).to receive(:send_notification)
      end

      it 'returns a success message' do
        allow(Account).to receive(:reset_current_account)
        expect(service.call).to eq({ status: 'success', message: "#{email} Freshservice Support Agent Activated." })
      end
    end

    context 'when an exception occurs during the process' do
      before do
        allow(service).to receive(:fetch_user).and_return(nil)
        allow(service).to receive(:create_fw_agent).and_raise(StandardError, 'Test exception')
      end

      it 'logs an error and returns an error message' do
        allow(Account).to receive(:reset_current_account)
        expect(Rails.logger).to receive(:error).with(/Exception while creating freshservice support agent => Test exception/)
        expect(service.call).to eq({ status: 'error', message: "Exception while creating freshservice support agent.=> Test exception" })
      end
    end

  end

  describe '#fetch_user' do
    context 'when user exists' do
      it 'returns the existing user' do
        expect(service.send(:fetch_user, @user.email)).to eq(@user)
      end
    end

    context 'when user does not exist' do
      it 'returning nil' do
        expect(service.send(:fetch_user, Faker::Internet.email)).to eq(nil)
      end
    end
  end

  describe '#create_user_roles' do
    let(:account_wide_role_ids) { [1, 2] }
    let(:workspace_ids) { [101, 102] }
    let(:workspace_wide_role_ids) { [201, 202] }

    before do
      allow(service).to receive(:fetch_account_wide_role_ids).and_return(account_wide_role_ids)
      allow(service).to receive(:fetch_workspace_ids).and_return(workspace_ids)
      allow(service).to receive(:fetch_workspace_wide_role_ids).and_return(workspace_wide_role_ids)
      allow(service).to receive(:create_account_wide_roles).and_return([101])
      allow(service).to receive(:create_workspace_wide_roles)
    end

    it 'creates user roles and returns workspace IDs' do
      result = service.send(:create_user_roles)
      expect(result).to match_array([101, 102])
      expect(service).to have_received(:create_account_wide_roles).with(account_wide_role_ids)
      expect(service).to have_received(:create_workspace_wide_roles).with(workspace_ids, workspace_wide_role_ids)
    end

    context 'when an error occurs' do
      before do
        allow(service).to receive(:create_account_wide_roles).and_raise(StandardError, 'Test error')
        allow(Rails.logger).to receive(:error)
      end

      it 'logs the error' do
        expect(Rails.logger).to receive(:error).with(/Error creating account wide roles: Test error/)
        expect { service.send(:create_user_roles) }.to raise_error(StandardError, 'Test error')
      end
    end
  end

  describe '#fetch_account_wide_role_ids' do
    context 'when account has freshworks support with account-wide role IDs' do
      let(:account_wide_role_ids) { [1, 2, 3] }

      before do
        allow(account).to receive(:freshworks_support).and_return(double('FreshworksSupport', account_wide_role_ids: account_wide_role_ids))
      end

      it 'returns the account-wide role IDs' do
        expect(service.send(:fetch_account_wide_role_ids)).to eq(account_wide_role_ids)
      end
    end

    context 'when account does not have freshworks support' do
      before do
        allow(account).to receive(:freshworks_support).and_return(nil)
      end

      it 'returns an empty array' do
        expect(service.send(:fetch_account_wide_role_ids)).to eq([])
      end
    end
  end

  describe '#fetch_workspace_ids' do
    context 'when account has freshworks support with workspace IDs' do
      let(:workspace_ids) { [101, 102, 103] }

      before do
        allow(account).to receive(:freshworks_support).and_return(double('FreshworksSupport', workspace_ids: workspace_ids))
      end

      it 'returns the workspace IDs' do
        expect(service.send(:fetch_workspace_ids)).to eq(workspace_ids)
      end
    end

    context 'when account does not have freshworks support' do
      before do
        allow(account).to receive(:freshworks_support).and_return(nil)
      end

      it 'returns an empty array' do
        expect(service.send(:fetch_workspace_ids)).to eq([])
      end
    end
  end

  describe '#fetch_workspace_wide_role_ids' do
    context 'when account has freshworks support with workspace-wide role IDs' do
      let(:workspace_wide_role_ids) { [301, 302, 303] }

      before do
        allow(account).to receive(:freshworks_support).and_return(double('FreshworksSupport', workspace_wide_role_ids: workspace_wide_role_ids))
      end

      it 'returns the workspace-wide role IDs' do
        expect(service.send(:fetch_workspace_wide_role_ids)).to eq(workspace_wide_role_ids)
      end
    end

    context 'when account does not have freshworks support' do
      before do
        allow(account).to receive(:freshworks_support).and_return(nil)
      end

      it 'returns an empty array' do
        expect(service.send(:fetch_workspace_wide_role_ids)).to eq([])
      end
    end
  end

  describe '#build_params_for_email_notification' do
    let(:access_end_date) { Time.zone.parse('2023-12-31 15:30:00') }
    let(:expected_params) do
      {
        agent_email: 'test@freshworks.com',
        access_till_date: '31-12-2023',
        access_till_time: '15:30',
        agent_name: 'Test',
        agents_url: 'https://example.com/agents'
      }
    end

    before do
      allow(account).to receive(:freshworks_support).and_return(double('FreshworksSupport', access_end_date: access_end_date))
      allow(account).to receive(:full_domain_url).and_return('https://example.com')
      service.instance_variable_set(:@account, account)
      service.instance_variable_set(:@email, 'test@freshworks.com')
    end

    it 'returns the correct email notification parameters' do
      result = service.send(:build_params_for_email_notification)
      expect(result).to eq(expected_params)
    end

    it 'handles nil freshworks_support gracefully' do
      allow(account).to receive(:freshworks_support).and_return(nil)
      result = service.send(:build_params_for_email_notification)
      expect(result[:access_till_date]).to be_nil
      expect(result[:access_till_time]).to be_nil
    end

    it 'handles nil access_end_date gracefully' do
      allow(account).to receive(:freshworks_support).and_return(double('FreshworksSupport', access_end_date: nil))
      result = service.send(:build_params_for_email_notification)
      expect(result[:access_till_date]).to be_nil
      expect(result[:access_till_time]).to be_nil
    end
  end

  describe '#check_configuration_enable' do
    context 'when freshworks support configuration is active' do
      before do
        allow(account).to receive(:freshworks_support).and_return(double('FreshworksSupport', active?: true))
      end

      it 'does not raise an error' do
        expect { service.send(:check_configuration_enable) }.not_to raise_error
      end
    end

    context 'when freshworks support configuration is not active' do
      before do
        allow(account).to receive(:freshworks_support).and_return(double('FreshworksSupport', active?: false))
      end

      it 'raises a RuntimeError' do
        expect { service.send(:check_configuration_enable) }.to raise_error(RuntimeError, 'Freshworks support configuration is not active for this account.')
      end
    end

    context 'when freshworks support configuration is nil' do
      before do
        allow(account).to receive(:freshworks_support).and_return(nil)
      end

      it 'raises a RuntimeError' do
        expect { service.send(:check_configuration_enable) }.to raise_error(RuntimeError, 'Freshworks support configuration is not active for this account.')
      end
    end
  end

  describe '#create_account_wide_roles' do
    let(:account_wide_role_ids) { [1, 2] }
    let(:roles) do
      [
        double('Role', id: 1, admin_role?: true),
        double('Role', id: 2, admin_role?: false)
      ]
    end

    before do
      allow(account).to receive(:roles_from_cache).and_return(roles)
      service.instance_variable_set(:@user, @agent)
      service.instance_variable_set(:@params, {})
    end

    it 'creates account-wide roles and returns workspace IDs' do
      result = service.send(:create_account_wide_roles, account_wide_role_ids)
      expect(result).to match_array([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, Workspace::PRIMARY_WORKSPACE_DISPLAY_ID])
      expect(service.instance_variable_get(:@params)[:user_attributes][:user_roles_attributes].size).to eq(2)
    end

    context 'when an error occurs' do
      before do
        allow(account).to receive(:roles_from_cache).and_raise(StandardError, 'Test error')
        allow(Rails.logger).to receive(:error)
      end

      it 'logs the error and raises a RuntimeError' do
        expect(Rails.logger).to receive(:error).with(/Error in create_account_wide_roles: Test error/)
        expect { service.send(:create_account_wide_roles, account_wide_role_ids) }.to raise_error(RuntimeError, /Failed to create account-wide roles: Test error/)
      end
    end
  end

  describe '#map_workspace' do
    let(:workspace_ids) { [101, 102] }
    let(:user) { double('User', id: 1, email: 'test@freshworks.com') }
    let(:workspace_privilege) { double('WorkspacePrivilege', save: true) }

    before do
      service.instance_variable_set(:@user, user)
      allow(WorkspacePrivilege).to receive(:find_or_initialize_by).and_return(workspace_privilege)
      allow(Rails.logger).to receive(:info)
      allow(Rails.logger).to receive(:error)
    end

    it 'creates workspace privileges for the given workspace IDs' do
      expect(workspace_privilege).to receive(:save).twice.and_return(true)
      service.send(:map_workspace, workspace_ids)
    end

    context 'when saving a workspace privilege fails' do
      before do
        allow(workspace_privilege).to receive(:save).and_return(false)
        allow(workspace_privilege).to receive(:errors).and_return(double('Errors', full_messages: ['Test error']))
      end

      it 'raises a RuntimeError and logs the error' do
        expect(Rails.logger).to receive(:error).with(/Failed to create WorkspacePrivilege: Test error/)
        expect do
          service.send(:map_workspace, workspace_ids)
        end.to raise_error(RuntimeError, /Failed to create WorkspacePrivilege: Test error/)
      end
    end
  end

  describe '#create_workspace_wide_roles' do
    let(:workspace_ids) { [101, 102] }
    let(:workspace_wide_role_ids) { [201, 202] }

    before do
      service.instance_variable_set(:@user, @agent)
      service.instance_variable_set(:@params, {})
      allow(Rails.logger).to receive(:error)
    end

    it 'creates user roles for each workspace and role combination' do
      allow(RoleAssignmentService::Create).to receive_message_chain(:new, :call).and_return(true)
      expect(RoleAssignmentService::Create).to receive(:new).exactly(4).times
      service.send(:create_workspace_wide_roles, workspace_ids, workspace_wide_role_ids)
      expect(service.instance_variable_get(:@params)[:user_attributes][:user_roles_attributes].size).to eq(4)
    end

    context 'when an error occurs' do
      before do
        allow(RoleAssignmentService::Create).to receive_message_chain(:new, :call).and_raise(StandardError, 'Test error')
      end

      it 'logs the error and raises a RuntimeError' do
        expect(Rails.logger).to receive(:error).with(/Error in create_workspace_wide_roles: Test error/)
        expect do
          service.send(:create_workspace_wide_roles, workspace_ids, workspace_wide_role_ids)
        end.to raise_error(RuntimeError, /Failed to create workspace-wide roles: Test error/)
      end
    end
  end
  describe '#send_notification' do
    let(:user) { double('User', agent: double('Agent')) }
    let(:notification_params) { { agent_email: 'test@freshworks.com', access_till_date: '31-12-2023', access_till_time: '15:30', agent_name: 'Test', agents_url: 'https://example.com/agents' } }

    before do
      service.instance_variable_set(:@user, user)
      allow(service).to receive(:build_params_for_email_notification).and_return(notification_params)
      allow(user.agent).to receive(:support_agent_create_notification_to_admins)
      allow(user.agent).to receive(:support_agent_create_notification_to_agent)
    end

    it 'sends notifications to admins and the agent' do
      expect(user.agent).to receive(:support_agent_create_notification_to_admins).with(user, notification_params)
      expect(user.agent).to receive(:support_agent_create_notification_to_agent).with(user, notification_params)

      service.send(:send_notification)
    end
  end
  it 'raises a RuntimeError when user creation fails' do
    allow(UserCreateService).to receive(:new).and_return(double('UserCreateService', call: nil))

    expect { service.send(:create_fw_agent) }.to raise_error(RuntimeError, 'User creation failed.')
  end

end
