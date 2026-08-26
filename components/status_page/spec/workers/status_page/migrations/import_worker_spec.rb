# frozen_string_literal: true

require_relative '../../../spec_helper'

describe StatusPage::Migrations::ImportWorker do
  describe 'sidekiq options' do
    it { is_expected.to be_processed_in :freshstatus_migration }
    it { is_expected.to be_retryable 0 }
  end

  context 'for an existing account' do
    let(:args) do
      {
        account_id: account.id,
        workspace_id: Faker::Number.number(digits: 8).to_i,
        user_email: Faker::Internet.email,
        fst_account_id: Faker::Number.number(digits: 8).to_i
      }
    end

    describe '#enqueue' do
      it 'should enqueue worker and increase job size' do
        expect { described_class.enqueue(args) }.to change(described_class.jobs, :size).by(1)
      end
    end

    describe '#perform' do
      context 'when resync is true' do
        before do
          args[:resync] = true
        end

        it 'calls pre-validation and import service' do
          expect(StatusPage::Migrations::PreValidationService).to receive(:call).with(workspace_id: args[:workspace_id], resync: true)
          expect(StatusPage::Migrations::ImportService).to receive(:call).with(fst_account_id: args[:fst_account_id])
          subject.perform(args)
        end
      end

      context 'when resync is not given' do
        it 'calls pre-validation and import service' do
          expect(StatusPage::Migrations::PreValidationService).to receive(:call).with(workspace_id: args[:workspace_id], resync: nil)
          expect(StatusPage::Migrations::ImportService).to receive(:call).with(fst_account_id: args[:fst_account_id])
          subject.perform(args)
        end
      end

      it 'logs error if pre-validation fails' do
        allow(StatusPage::Migrations::PreValidationService).to receive(:call).and_raise(StandardError.new('Error'))
        expect(Rails.logger).to receive(:error).with(/#{StatusPage::Migrations::Constants::LOG_ERROR} #{described_class.name} - Failed to import for FST Account ID: #{args[:fst_account_id]} | Freshservice Account ID: #{account.id} with error: Error | Backtrace: .*/)
        subject.perform(args)
      end

      it 'logs error if import fails' do
        allow(StatusPage::Migrations::PreValidationService).to receive(:call)
        allow(StatusPage::Migrations::ImportService).to receive(:call).and_raise(StandardError.new('Error'))
        expect(Rails.logger).to receive(:error).with(/#{StatusPage::Migrations::Constants::LOG_ERROR} #{described_class.name} - Failed to import for FST Account ID: #{args[:fst_account_id]} | Freshservice Account ID: #{account.id} with error: Error | Backtrace: .*/)
        subject.perform(args)
      end
    end
  end
end
