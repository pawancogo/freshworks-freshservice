# frozen_string_literal: true
require 'spec_helper'
RSpec.describe ServiceObjects::RoleAssignment::Update, type: :unit do
  let(:account) { @account }
  let(:user) { add_agent(@account) }
  let(:role) { @account.roles.last }
  let(:role_hash) { { role_id: role.id, user_id: user.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'], group_id: nil, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID } }
  let(:user_role) { RoleAssignmentService::Create.new({role_hash: role_hash, user_obj: user}).call }
  let(:params) { { scope: User::SCOPE_MAPPING_BY_TOKEN['member_groups'] } }
  let(:args) { { user_role_obj: user_role, user_role_params: params, options: { perform_validation: true } } }
  subject(:service) { described_class.new(args) }

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(Rails.logger).to receive(:info)
    allow(Rails.logger).to receive(:error)
  end

  describe '#initialize' do
    it 'sets the user role from args' do
      expect(service.user_role.attributes).to eq(user_role.attributes)
    end

    it 'sets the params from args' do
      expect(service.params).to eq(params)
    end
  end

  describe '#call' do
    context 'when user role is updated successfully' do
      it 'returns the reloaded user_role' do
        result = service.call
        expect(result.attributes).to eq(user_role.attributes)
        expect(result.scope).to eq(params[:scope])
      end

      it 'calls update on user_role with params' do
        expect(service.user_role).to receive(:update).with(params)
        service.call
      end

      it 'logs success message' do
        expect(Rails.logger).to receive(:info).with('User role successfully updated via service object')
        service.call
      end

      it 'calls before_save_actions' do
        expect(service).to receive(:before_save_actions)
        service.call
      end

      it 'calls update_user_role' do
        expect(service).to receive(:update_user_role)
        service.call
      end

      it 'calls after_commit_actions' do
        expect(service).to receive(:after_commit_actions)
        service.call
      end

      it 'calls revert_allow_save' do
        expect(service).to receive(:revert_allow_save)
        service.call
      end

    end

    context 'when params are not present' do
      let(:params) { nil }

      it 'saves without params and respects validation option' do
        expect(service.user_role).to receive(:save).with(validate: true)
        expect(service.user_role).not_to receive(:update)
        service.call
      end
    end

    context 'when params are empty' do
      let(:params) { {} }

      it 'saves with empty params and respects validation option' do
        expect(service.user_role).to receive(:save).with(validate: true)
        expect(service.user_role).not_to receive(:update)
        service.call
      end
    end

    context 'when user role has errors' do
      let(:error_messages) { ['Scope is invalid', 'Group cannot be blank'] }

      before do
        allow(service.user_role).to receive_message_chain(:errors, :full_messages, :to_sentence).and_return(error_messages.join(', '))
        allow(service).to receive(:update_user_role).and_return(false)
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

      it 'does not reload the user_role' do
        allow(service).to receive(:log_errors).and_return(true)
        expect(service.user_role).not_to receive(:reload)
        service.call
      end
    end

    context 'when can sync role to freshid' do
      before do
        allow(service).to receive(:can_sync_role_to_freshid?).and_return(true)
        allow(service.user_role).to receive(:update_freshid_user_role_mapping)
      end

      it 'updates freshid user role mapping after commit' do
        expect(service.user_role).to receive(:update_freshid_user_role_mapping)
        service.call
      end
    end

    context 'when exception occurs during update' do
      let(:error) { StandardError.new('Database connection failed') }

      before do
        allow(service.user_role).to receive(:update).and_raise(error)
      end

      it 'logs the exception with backtrace' do
        expect(Rails.logger).to receive(:error).with(/Exception while updating the user role via service obj => Database connection failed/)
        service.call
      end

      it 'returns nil' do
        expect(service.call).to be_nil
      end
    end
  end
end
