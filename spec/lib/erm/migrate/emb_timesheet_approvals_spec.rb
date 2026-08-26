# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Erm::Migrate::EmbTimesheetApprovals, type: :unit do
  describe '.execute!' do
    let(:account) { @account }
    let(:logger) { double('logger') }

    before do
      allow(Rails).to receive(:logger).and_return(logger)
      allow(Account).to receive(:current).and_return(account)
    end

    context 'when seeding is successful' do
      it 'calls Seeds::FixtureHandler.seed with correct parameters' do
        expect(Seeds::FixtureHandler).to receive(:seed).with(:account, ['time_tracking_configs'])

        described_class.execute!
      end

      it 'accepts optional arguments hash' do
        expect(Seeds::FixtureHandler).to receive(:seed).with(:account, ['time_tracking_configs'])

        described_class.execute!(some_arg: 'value')
      end

      it 'does not log any errors when seeding succeeds' do
        allow(Seeds::FixtureHandler).to receive(:seed).with(:account, ['time_tracking_configs'])
        expect(logger).not_to receive(:error)

        described_class.execute!
      end
    end

    context 'when seeding fails' do
      let(:error_message) { 'Seeding failed' }
      let(:exception) { StandardError.new(error_message) }

      before do
        allow(Seeds::FixtureHandler).to receive(:seed).with(:account, ['time_tracking_configs']).and_raise(exception)
      end

      it 'catches the exception and logs an error' do
        expect(logger).to receive(:error).with("TimeTrackingConfigs seeding failed for account #{account.id}: #{error_message}")

        described_class.execute!
      end

      it 'does not re-raise the exception' do
        allow(logger).to receive(:error)

        expect { described_class.execute! }.not_to raise_error
      end

      it 'includes account ID in the error message' do
        expect(account).to receive(:id).and_return(123)
        expect(logger).to receive(:error).with("TimeTrackingConfigs seeding failed for account 123: #{error_message}")

        described_class.execute!
      end
    end

    context 'when different exceptions occur' do
      let(:runtime_error) { RuntimeError.new('Runtime error occurred') }
      let(:name_error) { NameError.new('Name error occurred') }

      it 'handles RuntimeError' do
        allow(Seeds::FixtureHandler).to receive(:seed).and_raise(runtime_error)
        expect(logger).to receive(:error).with("TimeTrackingConfigs seeding failed for account #{account.id}: Runtime error occurred")

        described_class.execute!
      end

      it 'handles NameError' do
        allow(Seeds::FixtureHandler).to receive(:seed).and_raise(name_error)
        expect(logger).to receive(:error).with("TimeTrackingConfigs seeding failed for account #{account.id}: Name error occurred")

        described_class.execute!
      end
    end
  end
end
