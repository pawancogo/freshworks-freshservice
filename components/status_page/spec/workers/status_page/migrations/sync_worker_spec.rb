# frozen_string_literal: true

require_relative '../../../spec_helper'

describe StatusPage::Migrations::SyncWorker do
  let(:args) do
    {
      fst_account_id: Faker::Number.number(digits: 8).to_i,
      workspace_id: Workspace.primary_workspace.display_id
    }
  end

  describe 'sidekiq options' do
    it { is_expected.to be_processed_in :freshstatus_migration }
    it { is_expected.to be_retryable 0 }
  end

  describe '#enqueue' do
    it 'should enqueue worker and increase job size' do
      expect { described_class.enqueue(args) }.to change(described_class.jobs, :size).by(1)
    end
  end

  describe '#perform' do
    before do
      allow(StatusPage::Migrations::Sync::ImportService).to receive(:call)
    end

    it 'calls import service' do
      expect(StatusPage::Migrations::Sync::ImportService).to receive(:call).with(fst_account_id: args[:fst_account_id], workspace_id: args[:workspace_id])
      subject.perform(args)
    end

    it 'does not call account activation service' do
      expect(StatusPage::Migrations::AccountActivationService).not_to receive(:call)
      subject.perform(args)
    end

    it 'logs error if import fails' do
      allow(StatusPage::Migrations::Sync::ImportService).to receive(:call).and_raise(StandardError.new('Error'))
      expect(Rails.logger).to receive(:error).with(/#{StatusPage::Migrations::Constants::LOG_ERROR} #{described_class.name} - Failed to sync for FST Account ID: #{args[:fst_account_id]} | Freshservice Account ID: #{Account.current.id} with error: Error | Backtrace: .*/)
      subject.perform(args)
    end

    it 'logs start and end of the worker' do
      expect(Rails.logger).to receive(:info).with("#{StatusPage::Migrations::Constants::LOG_INFO} #{described_class.name} - Syncing for FST Account ID: #{args[:fst_account_id]} | Freshservice Account ID: #{Account.current.id}")
      expect(Rails.logger).to receive(:info).with("#{StatusPage::Migrations::Constants::LOG_INFO} #{described_class.name} - Synced for FST Account ID: #{args[:fst_account_id]} | Freshservice Account ID: #{Account.current.id}")
      subject.perform(args)
    end

    context 'for new account' do
      before do
        args[:new_account] = true
      end

      it 'calls account activation service' do
        expect(StatusPage::Migrations::AccountActivationService).to receive(:call)
        subject.perform(args)
      end
    end
  end
end
