# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ExecutiveInsightsRoleDowngradeWorker, type: :worker do
  describe 'sidekiq options' do
    it { is_expected.to be_processed_in :signup }
    it { is_expected.to be_retryable 3 }
  end

  describe '#perform' do
    let(:current_account) { Account.current }
    let(:role_name) { Itil::RolesConstants::EXECUTIVE_INSIGHTS_ROLE_NAME }

    before do
      allow(Account.current).to receive(:features_included?).and_return(false)
      allow(Account.current).to receive(:features_included?).with(:executive_insights_role).and_return(false)
    end

    context 'when executive_insights_role feature is still enabled' do
      before do
        allow(Account.current).to receive(:features_included?).with(:executive_insights_role).and_return(true)
      end

      let!(:role) do
        current_account.roles.create!(
          name: role_name,
          default: true,
          role_type: Role::ROLE_TYPES[:data]
        )
      end

      it 'skips role removal' do
        expect do
          subject.perform(nil)
        end.not_to change { current_account.roles.where(name: role_name, default: true).count }
      end

      it 'logs the skip reason' do
        allow(Rails.logger).to receive(:info)
        expect(Rails.logger).to receive(:info).with(/Executive Insights role feature is still enabled/)
        subject.perform(nil)
      end
    end

    context 'when Executive Insights role exists without users' do
      let!(:role) do
        current_account.roles.create!(
          name: role_name,
          default: true,
          role_type: Role::ROLE_TYPES[:data]
        )
      end

      it 'removes the Executive Insights role' do
        expect do
          subject.perform(nil)
        end.to change { current_account.roles.where(name: role_name, default: true).count }.by(-1)
      end

      it 'calls ServiceObjects::Role::Delete' do
        expect(ServiceObjects::Role::Delete).to receive(:new).with({ role_obj: role }).and_call_original
        subject.perform(nil)
      end

      it 'logs user count as 0' do
        allow(Rails.logger).to receive(:info)
        expect(Rails.logger).to receive(:info).with(/Found 0 user\(s\) assigned to Executive Insights role/)
        subject.perform(nil)
      end

      it 'logs success message' do
        allow(Rails.logger).to receive(:info)
        expect(Rails.logger).to receive(:info).with(/Successfully removed Executive Insights role/)
        subject.perform(nil)
      end
    end

    context 'when Executive Insights role exists with users assigned' do
      let!(:role) do
        current_account.roles.create!(
          name: role_name,
          default: true,
          role_type: Role::ROLE_TYPES[:data]
        )
      end

      let(:user1) { add_agent(current_account) }
      let(:user2) { add_agent(current_account) }

      let!(:user_role1) do
        UserRole.create!(
          user_id: user1.id,
          role_id: role.id,
          account_id: current_account.id,
          workspace_id: 1,
          scope: 0
        )
      end

      let!(:user_role2) do
        UserRole.create!(
          user_id: user2.id,
          role_id: role.id,
          account_id: current_account.id,
          workspace_id: 1,
          scope: 0
        )
      end

      it 'logs the user count before removal' do
        allow(Rails.logger).to receive(:info)
        expect(Rails.logger).to receive(:info).with(/Found 2 user\(s\) assigned to Executive Insights role/)
        subject.perform(nil)
      end

      it 'unassigns all users from the role' do
        expect do
          subject.perform(nil)
        end.to change { UserRole.where(role_id: role.id).count }.from(2).to(0)
      end

      it 'removes the role after unassigning users' do
        subject.perform(nil)
        expect(current_account.roles.exists?(id: role.id)).to be false
      end

      it 'logs success message' do
        allow(Rails.logger).to receive(:info)
        expect(Rails.logger).to receive(:info).with(/Successfully removed Executive Insights role/)
        subject.perform(nil)
      end
    end

    context 'when users have Executive Insights role along with other roles' do
      let!(:role) do
        current_account.roles.create!(
          name: role_name,
          default: true,
          role_type: Role::ROLE_TYPES[:data]
        )
      end

      let!(:other_role) do
        current_account.roles.create!(
          name: 'SD Agent',
          default: true,
          role_type: Role::ROLE_TYPES[:data],
          privilege_list: [:view_tickets, :create_tickets, :edit_tickets, :delete_tickets]
        )
      end

      let(:user) { add_agent(current_account) }

      let!(:executive_user_role) do
        UserRole.create!(
          user_id: user.id,
          role_id: role.id,
          account_id: current_account.id,
          workspace_id: 1,
          scope: 0
        )
      end

      let!(:other_user_role) do
        UserRole.create!(
          user_id: user.id,
          role_id: other_role.id,
          account_id: current_account.id,
          workspace_id: 1,
          scope: 0
        )
      end

      it 'removes only the Executive Insights role assignment' do
        expect do
          subject.perform(nil)
        end.to change { UserRole.where(role_id: role.id, user_id: user.id).count }.from(1).to(0)
      end

      it 'preserves other role assignments for the user' do
        subject.perform(nil)
        expect(UserRole.where(role_id: other_role.id, user_id: user.id).count).to eq(1)
      end
    end

    context 'when Executive Insights is the only role for a user' do
      let!(:role) do
        current_account.roles.create!(
          name: role_name,
          default: true,
          role_type: Role::ROLE_TYPES[:data]
        )
      end

      let(:user) { add_agent(current_account) }

      before do
        UserRole.where(user_id: user.id).destroy_all
      end

      let!(:user_role) do
        UserRole.create!(
          user_id: user.id,
          role_id: role.id,
          account_id: current_account.id,
          workspace_id: 1,
          scope: 0
        )
      end

      it 'removes the Executive Insights role assignment' do
        expect do
          subject.perform(nil)
        end.to change { UserRole.where(role_id: role.id, user_id: user.id).count }.from(1).to(0)
      end

      it 'user has no roles after deletion' do
        subject.perform(nil)
        expect(UserRole.where(user_id: user.id).count).to eq(0)
      end
    end

    context 'when service object fails to delete the role' do
      let!(:role) do
        current_account.roles.create!(
          name: role_name,
          default: true,
          role_type: Role::ROLE_TYPES[:data]
        )
      end

      let(:delete_service) { double('DeleteService', call: nil) }
      let(:role_with_errors) { role.tap { |r| r.errors.add(:base, 'Deletion failed') } }

      before do
        allow(ServiceObjects::Role::Delete).to receive(:new).and_return(delete_service)
        allow(delete_service).to receive(:call).and_return(nil)
        allow_any_instance_of(ExecutiveInsightsRoleDowngradeWorker).to receive(:find_executive_insights_role).and_return(role_with_errors)
      end

      it 'logs error message' do
        expect(Rails.logger).to receive(:error).with(/Failed to remove Executive Insights role: Deletion failed/)
        subject.perform(nil)
      end

      it 'does not raise an error' do
        expect { subject.perform(nil) }.not_to raise_error
      end
    end

    context 'when Executive Insights role does not exist' do
      before do
        current_account.roles.where(name: role_name, default: true).destroy_all
        allow(Rails.logger).to receive(:info)
      end

      it 'returns early without errors' do
        expect { subject.perform(nil) }.not_to raise_error
      end

      it 'logs that role was not found' do
        expect(Rails.logger).to receive(:info).with(/Executive Insights role not found for account #{current_account.id}/)
        subject.perform(nil)
      end

      it 'does not call the service object' do
        expect(ServiceObjects::Role::Delete).not_to receive(:new)
        subject.perform(nil)
      end
    end

    context 'when an exception occurs' do
      let!(:role) do
        current_account.roles.create!(
          name: role_name,
          default: true,
          role_type: Role::ROLE_TYPES[:data]
        )
      end

      before do
        allow(ServiceObjects::Role::Delete).to receive(:new).and_raise(StandardError.new('Service error'))
      end

      it 'handles the error gracefully' do
        expect { subject.perform(nil) }.not_to raise_error
      end

      it 'logs the error' do
        expect(Rails.logger).to receive(:error).with(/Failed to remove Executive Insights role/)
        subject.perform(nil)
      end

      it 'notifies NewRelic' do
        expect(NewRelic::Agent).to receive(:notice_error)
        subject.perform(nil)
      end
    end
  end
end
