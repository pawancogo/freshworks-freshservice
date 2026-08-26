# frozen_string_literal: true
require 'spec_helper'
RSpec.describe ServiceObjects::RoleAssignment::Create, type: :unit do
  let(:account) { @account }
  let(:user) { add_agent(@account) }
  let(:role) { @account.roles.last }
  let(:role_hash) { { role_id: role.id, user_id: user.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'], group_id: nil, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID } }
  let(:user_role) { UserRole.new(role_hash) }
  let(:args) { { role_hash: role_hash, user_obj: user, options: { perform_validation: true } } }
  let(:service) { described_class.new(args) }

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(Rails.logger).to receive(:info)
    allow(Rails.logger).to receive(:error)
  end

  describe '#initialize' do
    it 'initializes with correct attributes' do
      expect(service.args).to eq(args)
      expect(service.account).to eq(account)
      expect(service.user).to eq(user)
      expect(service.role_hash).to eq(role_hash)
      expect(service.instance_variable_get(:@user_role).attributes).to eq(user_role.attributes)
    end

    it 'when user_role_obj is provided' do
      args_with_user_role = args.merge(user_role_obj: user_role)
      service_with_role = described_class.new(args_with_user_role)
      expect(service_with_role.instance_variable_get(:@user_role).attributes).to eq(user_role.attributes)
    end
  end

  describe '#call' do
    context 'when user role is created successfully' do
      it 'returns the user_role' do
        result = service.call
        expect(result.role_id).to eq(args[:role_hash][:role_id])
        expect(result.user_id).to eq(args[:role_hash][:user_id])
        expect(result.scope).to eq(args[:role_hash][:scope])
        expect(result.workspace_id).to eq(args[:role_hash][:workspace_id])
      end

      it 'logs success message' do
        expect(Rails.logger).to receive(:info).with('User role successfully created via service object')
        service.call
      end

      it 'calls before_save_actions' do
        expect(service).to receive(:before_save_actions)
        service.call
      end

      it 'calls before_save_actions and its methods' do
        allow(service.user_role).to receive_message_chain(:account_id, :nil?).and_return(true)
        allow(service.user_role).to receive_message_chain(:workspace_id, :nil?).and_return(true)
        expect(service.user_role).to receive(:set_account_id)
        expect(service.user_role).to receive(:set_workspace_id)
        service.call
      end

      it 'calls before_commit_actions' do
        expect(service).to receive(:before_commit_actions)
        service.call
      end

      it 'calls create_user_role' do
        expect(service).to receive(:create_user_role).and_return(true)
        service.call
      end

      it 'calls after_commit_actions' do
        expect(service).to receive(:after_commit_actions)
        service.call
      end

      it 'reverts allow_save in ensure block' do
        expect(service).to receive(:revert_allow_save)
        service.call
      end
    end

    context 'when user role needs co-pilot usage update' do
      before do
        allow(service.user_role).to receive(:update_co_pilot_usage?).and_return(true)
      end

      it 'increments co-pilot usage before commit' do
        expect(service.user_role).to receive(:incr_co_pilot_usage)
        service.call
      end
    end

    context 'when user role has errors' do
      let(:error_messages) { ['Role is invalid', 'Scope cannot be blank'] }
      before do
        allow(service.user_role).to receive_message_chain(:errors, :full_messages, :to_sentence).and_return(error_messages.join(', '))
        allow(service).to receive(:create_user_role).and_return(false)
        allow(service).to receive(:user_role_has_errors?).and_return(true)
      end

      it 'returns nil' do
        allow(service).to receive(:log_errors).and_return(true)
        expect(service.call).to be_nil
      end

      it 'logs the errors' do
        expect(Rails.logger).to receive(:error).with("Transaction rolled back due to user_role errors: #{error_messages.join(', ')}")
        service.call
      end

      it 'still reverts allow_save to false' do
        expect(service.user_role).to receive(:allow_save=).with(false)
        service.call
      end
    end

    context 'when can sync role to freshid' do
      before do
        allow(service).to receive(:can_sync_role_to_freshid?).and_return(true)
        allow(service.user_role).to receive(:create_freshid_user_role_mapping)
      end

      it 'creates freshid user role mapping after commit' do
        expect(service.user_role).to receive(:create_freshid_user_role_mapping)
        service.call
      end
    end

    context 'when exception occurs during creation' do
      let(:error) { StandardError.new('Database connection failed') }
      before do
        allow(service.user_role).to receive(:save).and_raise(error)
      end

      it 'logs the exception with backtrace' do
        expect(Rails.logger).to receive(:error).with(/Exception while creating the user role via service obj => Database connection failed/)
        service.call
      end

      it 'returns nil' do
        expect(service.call).to be_nil
      end
    end
  end
end
