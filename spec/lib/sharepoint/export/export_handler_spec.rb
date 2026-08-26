# frozen_string_literal: true
require 'rails_helper'
require 'timecop'
RSpec.describe Sharepoint::Export::ExportHandler, type: :service do
  let(:sync_threshold) { Sharepoint::Export::ExportHandler::SYNC_THRESHOLD }
  let(:sync_id) { 'sync-789' }
  let(:status) { 'failed' }
  let(:connector_id) { 'conn-456' }
  let(:connector) { double(Sharepoint::Connector, datasource_id: connector_id, id: connector_id) }
  let(:user) { instance_double(User, id: 99, language: nil) }
  let(:account) { instance_double(Account, id: 99) }

  subject(:handler) do
    described_class.new(
      connector: connector,
      sync_id: sync_id
    )
  end

  before do
    allow(User).to receive(:current).and_return(user)
    allow(Account).to receive(:current).and_return(account)
  end

  describe '#call' do
    let(:initial_params) { { status: status, sync_id: sync_id, page: 1, per_page: sync_threshold } }
    let(:records_data) { [{ title: 'Doc 1', reason: 'NA' }] }
    let(:initial_response) { { 'total' => total_records.to_s, 'records' => records_data } }

    before do
      allow(connector).to receive(:sync_details).with(initial_params).and_return(initial_response)
      allow(handler).to receive(:perform_sync_export)
      allow(handler).to receive(:perform_async_export)
    end
    context 'when total records is below or at the SYNC_THRESHOLD (Synchronous Export)' do
      let(:total_records) { sync_threshold - 1 }

      it 'calls perform_sync_export' do
        expect(handler).to receive(:perform_sync_export).with(initial_response)
        expect(handler).not_to receive(:perform_async_export)
        handler.call
      end
    end
    context 'when total records is above the SYNC_THRESHOLD (Asynchronous Export)' do
      let(:total_records) { sync_threshold + 1 }

      it 'calls perform_async_export with the total count' do
        expect(handler).to receive(:perform_async_export)
        expect(handler).not_to receive(:perform_sync_export)
        handler.call
      end
    end
  end
  describe '#perform_sync_export' do
    let(:records) { [{ title: 'Small File' }] }
    let(:response) { { records: records } }
    let(:mock_csv) { "Document title,Failure reason\n\"Small File\",\"\"\n" }

    before do
      allow(Sharepoint::Export::CsvGenerator).to receive(:generate_csv).with(records: records).and_return(mock_csv)
      allow(Sharepoint::Export::CsvGenerator).to receive(:filename).and_return('test_file.csv')
    end

    it 'calls CsvGenerator with the records and returns headers and csv content' do
      result = handler.send(:perform_sync_export, response)
      expect(Sharepoint::Export::CsvGenerator).to have_received(:generate_csv).with(records: records)
      expect(result[:body]).to eq(mock_csv)
    end
  end

  describe '#perform_async_export' do
    it 'enqueues the Sidekiq job with correct parameters' do
      expected_worker_params = handler.send(:worker_params)
      expect(SidekiqWorker).to receive(:enqueue).with(
        SharepointAsyncExportWorker,
        expected_worker_params
      )
      handler.send(:perform_async_export)
    end

    it 'returns the correct asynchronous response structure' do
      allow(SidekiqWorker).to receive(:enqueue)
      expected_response = handler.send(:async_export_response)
      result = handler.send(:perform_async_export)
      expect(result[:header]).to eq(nil) # Empty headers
      expect(result[:body]).to eq(expected_response)
    end
  end
  describe '#async_export_response' do
    it 'returns the correct hash structure for async export acknowledgement' do
      expected_response = {
        type: :async,
        response: {
          export_type: 'email_attachment'
        }
      }
      expect(handler.send(:async_export_response)).to eq(expected_response)
    end
  end
  describe '#worker_params' do
    let(:params) { handler.send(:worker_params) }

    it 'generates a hash with all necessary worker arguments' do
      expect(params).to eq({
                             connector_id: connector_id,
                             sync_id: sync_id,
                             status: status,
                             user_id: user.id,
                             account_id: account.id,
                             language: nil
                           })
    end
  end
  describe '#response_headers_for_instant_download' do
    let(:headers) do
      # Freeze time for predictable filename generation
      Timecop.freeze(Time.zone.local(2025, 1, 1, 10, 0, 0)) do
        handler.send(:response_headers_for_instant_download)
      end
    end
  end
end
