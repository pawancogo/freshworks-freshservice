# frozen_string_literal: false

RSpec.describe PopulateWorkspaceData, type: :worker do
  describe '#perform' do
    context 'when fixture_path is not provided' do
      it 'does not proceed with seeding' do
        expect(SeedFu::PopulateSeed).not_to receive(:populate)
        described_class.new.perform({})
      end
    end

    context 'when fixture_path is provided' do
      let(:worker) { described_class.new }

      it 'seeds account-level fixtures if account_level_filter is present' do
        params = {
          account_level_filter: 'some_filter',
          fixture_path: 'path/to/fixture'
        }
        expect(SeedFu::PopulateSeed).to receive(:populate).with(params[:fixture_path], 'some_filter')

        worker.perform(params)
      end

      it 'seeds workspace-level fixtures if workspace_level_filter is present' do
        params = {
          workspace_level_filter: 'workspace_filter',
          fixture_path: 'path/to/fixture'
        }
        expect(SeedFu::PopulateSeed).to receive(:populate).with(params[:fixture_path], 'workspace_filter')

        worker.perform(params)
      end

      it 'logs errors and continues if an exception occurs' do
        params = {
          workspace_level_filter: 'workspace_filter',
          fixture_path: 'path/to/fixture'
        }
        allow(worker).to receive(:seed_data).and_raise(StandardError, 'Test error')

        expect(Rails.logger).to receive(:error).with(/Error while processing workspace fixtures/)
        expect(NewRelic::Agent).to receive(:notice_error)

        worker.perform(params)
      end
    end
  end

  describe '.sidekiq_retry_handler' do
    it 'logs and reports errors using NewRelic' do
      allow(described_class).to receive(:current_account).and_return(Account.current)
      error = StandardError.new('Sidekiq failure')
      msg = { 'jid' => '12345' }
      allow(NewRelic::Agent).to receive(:notice_error)
      expect(NewRelic::Agent).to receive(:notice_error).with(error, hash_including(:description))
      described_class.sidekiq_retry_handler(msg, error)
    end
  end
end
