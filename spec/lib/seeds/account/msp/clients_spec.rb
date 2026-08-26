# frozen_string_literal: true
require 'rails_helper'

RSpec.describe Seeds::Account::Msp::Clients, type: :model do

  before_all do
    @account = @account.make_current
    @agent.make_current
  end

  describe '.call', account_mode: :msp do
    it 'calls the seed method of the subclass' do
      expect_any_instance_of(described_class).to receive(:seed).once
      described_class.call
    end
  end

  describe '#seed', account_mode: :msp do

    it 'calls seed_default_clients' do
      expect_any_instance_of(described_class).to receive(:seed_default_clients)
      described_class.new.send(:seed)
    end
  end

  describe '#seed_default_clients' do

    let(:workspace_form) { instance_double('WorkspaceForm', id: 1) }
    before do
      allow(account).to receive(:workspace_form_from_cache).and_return(workspace_form)
      allow(workspace_form).to receive_messages(fields: [], active_multi_select_fields: [], custom_fields: [], flat_fields: [])
    end

    context 'when default clients are not present' do
      before do
        allow(account).to receive(:clients).and_return(double('Clients', exists?: false, create!: true))
      end

      it 'seeds the clients', account_mode: :msp do
        expect(account.clients).to receive(:create!).twice
        described_class.new.send(:seed_default_clients)
      end

      it 'rescues from errors and logs them', account_mode: :msp do
        allow(account.clients).to receive(:create!).and_raise(StandardError, 'Test error')
        expect(Rails.logger).to receive(:error).with(/Seeding default clients failed/)
        described_class.new.send(:seed_default_clients)
      end
    end

    context 'when default clients are already present' do
      before do
        allow(account).to receive(:clients).and_return(double('Clients', exists?: true, create!: true))
      end

      it 'does not create new clients' do
        expect(account.clients).not_to receive(:create!)
        described_class.new.send(:seed_default_clients)
      end
    end

    context 'when client creation fails' do
      let(:error) { StandardError.new('Client Creation failed') }

      before do
        allow(error).to receive(:backtrace).and_return(%w[line1 line2])
        allow(account.clients).to receive(:create!).and_raise(error)
      end

      it 'logs the error with exception message' do
        expected_error_msg = "Seeding default clients failed for account: #{current_account.id} - message: Client Creation failed with exception: line1\\nline2"
        expect(Rails.logger).to receive(:error).with(expected_error_msg)
        described_class.new.send(:seed_default_clients)
      end
    end

    context 'when an error occurs and backtrace is nil' do
      let(:error) { StandardError.new('Client Creation failed') }

      before do
        allow(account.clients).to receive(:create!).and_raise(error)
        allow(error).to receive(:backtrace).and_return(nil)
      end

      it 'logs the error without backtrace' do
        expected_error_msg = "Seeding default clients failed for account: #{current_account.id} - message: Client Creation failed with exception: "
        expect(Rails.logger).to receive(:error).with(expected_error_msg)
        described_class.new.send(:seed_default_clients)
      end
    end

    context 'when an error occurs and backtrace join returns nil' do
      let(:error) { StandardError.new('Client Creation failed') }
      let(:backtrace_array) { double('Array') }

      before do
        allow(account.clients).to receive(:create!).and_raise(error)
        allow(error).to receive(:backtrace).and_return(backtrace_array)
        allow(backtrace_array).to receive(:join).and_return(nil)
      end

      it 'logs the error with empty backtrace' do
        expected_error_msg = "Seeding default clients failed for account: #{current_account.id} - message: Client Creation failed with exception: "
        expect(Rails.logger).to receive(:error).with(expected_error_msg)
        described_class.new.send(:seed_default_clients)
      end
    end

    describe '#current_account' do
      it 'returns the current account' do
        expect(described_class.new.send(:current_account)).to eq(@account)
      end
    end

    describe 'sync main portal to fid' do
      it 'calls sync_main_portal_to_fid on the main portal' do
        expect(account.main_portal_from_cache).to receive(:sync_main_portal_to_fid)
        expect(account.main_portal_from_cache).to receive(:add_msp_client_mapping)
        described_class.new.send(:seed_default_clients)
      end

      context 'when er_rbac_platform_integration flag is enabled' do
        before do
          allow(current_account).to receive(:er_rbac_platform_integration?).and_return(true)
        end

        it 'does not call map_workspace_to_freshid (new approach via callbacks)' do
          expect_any_instance_of(User).not_to receive(:map_workspace_to_freshid)
          described_class.new.send(:seed_default_clients)
        end

        it 'creates workspace_user which triggers FreshID mapping via callback' do
          # Just verify that the new approach (callbacks) is used by checking WorkspaceUser creation
          initial_count = WorkspaceUser.count
          described_class.new.send(:seed_default_clients)
          expect(WorkspaceUser.count).to be > initial_count
        end
      end

      context 'when er_rbac_platform_integration flag is disabled' do
        before do
          allow(current_account).to receive(:er_rbac_platform_integration?).and_return(false)
        end

        it 'calls map_workspace_to_freshid (old approach)' do
          expect_any_instance_of(User).to receive(:map_workspace_to_freshid)
          described_class.new.send(:seed_default_clients)
        end

        it 'User.current is nil, finds org_admin and calls map_workspace_to_freshid' do
          allow(User).to receive(:current).and_return(nil)
          expect_any_instance_of(User).to receive(:map_workspace_to_freshid)
          described_class.new.send(:seed_default_clients)
        end
      end
    end
  end
end
