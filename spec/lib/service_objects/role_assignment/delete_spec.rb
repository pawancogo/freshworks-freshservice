# frozen_string_literal: true
require 'spec_helper'
RSpec.describe ServiceObjects::RoleAssignment::Delete, type: :unit do
  let(:account) { @account }
  let(:user) { add_agent(@account) }
  let(:role) { @account.roles.last }
  let(:role_hash) { { role_id: role.id, user_id: user.id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'], group_id: nil, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID } }
  let(:user_role) { RoleAssignmentService::Create.new({role_hash: role_hash, user_obj: user}).call }
  let(:service) { described_class.new(args) }
  let(:args) { { user_role_obj: user_role, user_obj: user } }

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(Rails.logger).to receive(:info)
    allow(Rails.logger).to receive(:error)
  end

  describe '#initialize' do
    it 'sets the user and user_role from args' do
      expect(service.user).to eq(user)
      expect(service.user_role.attributes).to eq(user_role.attributes)
    end
  end

  describe '#call' do
    context 'when user role is deleted successfully' do
      it 'delete user role' do
        service.call
        expect(user.user_roles.find_by(id: user_role.id)).to eq(nil)
      end

      it 'calls delete user role' do
        expect(service).to receive(:delete_user_role).and_return(true)
        service.call
      end

      it 'calls after commit actions' do
        expect(service).to receive(:after_commit_actions)
        service.call
      end

      it 'reverts allow destroy in ensure block' do
        expect(service).to receive(:revert_allow_destroy)
        service.call
      end
    end

    context 'when can sync user role to freshid' do
      before do
        allow(service).to receive(:can_sync_role_to_freshid?).and_return(true)
        allow(service.user_role).to receive(:delete_freshid_user_role_mapping)
      end

      it 'deletes freshid user role mapping after commit' do
        expect(service.user_role).to receive(:delete_freshid_user_role_mapping)
        service.call
      end
    end

    context 'when user role needs co-pilot usage update' do
      before do
        allow(service.user_role).to receive(:update_co_pilot_usage?).and_return(true)
      end

      it 'decrements co-pilot usage after commit' do
        expect(service.user_role).to receive(:decr_co_pilot_usage)
        service.call
      end
    end

    context 'when user role does not need co-pilot usage update' do
      before do
        allow(service.user_role).to receive(:update_co_pilot_usage?).and_return(false)
      end

      it 'does not decrement co-pilot usage' do
        expect(service.user_role).not_to receive(:decr_co_pilot_usage)
        service.call
      end
    end

    context 'when exception occurs during deletion' do
      let(:error) { StandardError.new('Database connection failed') }

      before do
        allow(service.user_role).to receive(:destroy).and_raise(error)
      end

      it 'logs the exception with backtrace' do
        expect(Rails.logger).to receive(:error).with(/Exception while deleting the user role via service obj => Database connection failed/)
        service.call
      end
    end
  end
end
