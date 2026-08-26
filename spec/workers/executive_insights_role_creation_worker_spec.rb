# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ExecutiveInsightsRoleCreationWorker, type: :worker do
  describe 'sidekiq options' do
    it { is_expected.to be_processed_in :signup }
    it { is_expected.to be_retryable 3 }
  end

  describe '#perform' do
    let(:current_account) { Account.current }

    before do
      current_account.roles.where(name: Itil::RolesConstants::EXECUTIVE_INSIGHTS_ROLE_NAME, default: true).destroy_all
      allow(Account.current).to receive(:er_executive_role?).and_return(true)
      allow(Account.current).to receive(:features_included?).and_return(false)
      allow(Account.current).to receive(:features_included?).with(:executive_insights_role).and_return(true)
    end

    context 'when er_executive_role flag is disabled' do
      before do
        allow(Account.current).to receive(:er_executive_role?).and_return(false)
      end

      it 'skips role creation' do
        expect do
          subject.perform(nil)
        end.not_to change { current_account.roles.where(name: Itil::RolesConstants::EXECUTIVE_INSIGHTS_ROLE_NAME, default: true).count }
      end

      it 'logs the skip reason' do
        allow(Rails.logger).to receive(:info)
        expect(Rails.logger).to receive(:info).with(/Executive Insights role flag is disabled/)
        subject.perform(nil)
      end
    end

    context 'when executive_insights_role feature is not enabled' do
      before do
        allow(Account.current).to receive(:features_included?).and_return(false)
      end

      it 'skips role creation' do
        expect do
          subject.perform(nil)
        end.not_to change { current_account.roles.where(name: Itil::RolesConstants::EXECUTIVE_INSIGHTS_ROLE_NAME, default: true).count }
      end

      it 'logs the skip reason' do
        allow(Rails.logger).to receive(:info)
        expect(Rails.logger).to receive(:info).with(/Executive Insights role feature is not enabled/)
        subject.perform(nil)
      end
    end

    context 'when Executive Insights role does not exist' do
      it 'creates the Executive Insights role' do
        expect do
          subject.perform(nil)
        end.to change { current_account.roles.where(name: Itil::RolesConstants::EXECUTIVE_INSIGHTS_ROLE_NAME, default: true).count }.by(1)
      end

      it 'creates role with correct attributes' do
        subject.perform(nil)
        role = current_account.roles.find_by(name: Itil::RolesConstants::EXECUTIVE_INSIGHTS_ROLE_NAME, default: true)
        expect(role).to be_present
        expect(role.default).to be true
        expect(role.role_type).to eq(Role::ROLE_TYPES[:data])
        expect(role.abilities).to include(:view_itil_advanced_reports)
      end
    end

    context 'when Executive Insights role already exists' do
      before do
        subject.perform(nil)
      end

      it 'does not create a duplicate role' do
        expect do
          subject.perform(nil)
        end.not_to change { current_account.roles.where(name: Itil::RolesConstants::EXECUTIVE_INSIGHTS_ROLE_NAME, default: true).count }
      end
    end

    context 'when role definition is not found' do
      before do
        allow_any_instance_of(ExecutiveInsightsRoleCreationWorker).to receive(:find_role_definition).and_return(nil)
      end

      it 'logs error and skips creation' do
        expect(Rails.logger).to receive(:error).with('Executive Insights role definition not found')
        subject.perform(nil)
      end

      it 'does not create a role' do
        expect do
          subject.perform(nil)
        end.not_to change { current_account.roles.count }
      end
    end

    context 'when role definition is invalid' do
      before do
        allow_any_instance_of(ExecutiveInsightsRoleCreationWorker).to receive(:find_role_definition).and_return([
          'Role Name',
          [:privilege1],
          'Description'
        ])
      end

      it 'logs error and skips creation' do
        expect(Rails.logger).to receive(:error).with('Invalid role definition for Executive Insights role')
        subject.perform(nil)
      end

      it 'does not create a role' do
        expect do
          subject.perform(nil)
        end.not_to change { current_account.roles.count }
      end
    end

    context 'when role creation fails' do
      let(:invalid_role_obj) { double('Role', errors: double(full_messages: ['Name is invalid'])) }
      let(:role_create_service) { double('RoleCreateService', call: nil) }

      before do
        allow(Helpdesk::Roles::GENERIC_SIGNUP_ITSM_ROLES).to receive(:find).and_return([
          Itil::RolesConstants::EXECUTIVE_INSIGHTS_ROLE_NAME,
          [:some_privilege],
          'Description',
          [],
          Role::ROLE_TYPES[:data]
        ])
        allow(Role).to receive(:new).and_return(invalid_role_obj)
        allow(RoleCreateService).to receive(:new).and_return(role_create_service)
      end

      it 'logs the validation errors' do
        expect(Rails.logger).to receive(:error).with('Failed to create Executive Insights role: Name is invalid')
        subject.perform(nil)
      end
    end

    context 'when an exception occurs' do
      before do
        allow(current_account.roles).to receive(:exists?).and_raise(StandardError.new('Database error'))
      end

      it 'handles the error gracefully' do
        expect { subject.perform(nil) }.not_to raise_error
      end

      it 'logs the error' do
        expect(Rails.logger).to receive(:error).with(/Failed to create Executive Insights role/)
        subject.perform(nil)
      end

      it 'notifies NewRelic' do
        expect(NewRelic::Agent).to receive(:notice_error)
        subject.perform(nil)
      end
    end
  end
end
