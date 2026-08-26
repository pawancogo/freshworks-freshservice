# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Sharepoint::Export::AsyncExport, type: :service do
  let(:per_page) { 300 }
  let(:params) do
    {
      user_id: 42,
      sync_id: 'sync-123',
      connector_id: 'conn-abc',
      status: 'failed'
    }
  end
  let(:async_export) { described_class.new(params: params) }

  describe '#call' do
    let(:mock_csv_content) { 'id,data\n1,test' }

    before do
      allow(async_export).to receive(:records).and_return(%w(record1 record2))
      allow(Sharepoint::Export::CsvGenerator).to receive(:generate_csv).and_return(mock_csv_content)
      allow(async_export).to receive(:send_csv_in_mail).with(mock_csv_content)
    end

    it 'calls send_csv_in_mail method' do
      expect(async_export).to receive(:send_csv_in_mail)
      async_export.call
    end
  end

  describe '#records' do
    let(:connector) { instance_double(Sharepoint::Connector) }
    let(:total_records) { 500 }
    let(:page1_records) { Array.new(per_page) { |i| "record_#{i + 1}" } }
    let(:page2_records) { Array.new(total_records - per_page) { |i| "record_#{per_page + i + 1}" } }
    before do
      allow(Sharepoint::Connector).to receive(:new).and_return(connector)
      allow(async_export).to receive(:get_page_data).and_call_original
      allow(Kernel).to receive(:sleep)
    end

    context 'when pagination requires multiple calls' do
      let(:page1_response) { {'total': total_records, 'records': page1_records}.with_indifferent_access }
      let(:page2_response) { {'total': total_records, 'records': page2_records}.with_indifferent_access }

      it 'fetches all records across multiple pages' do
        expect(async_export).to receive(:get_page_data).with(1).once.and_return(page1_response)
        expect(async_export).to receive(:get_page_data).with(2).once.and_return(page2_response)
        expect(Rails.logger).to receive(:info).with("Fetched 500 records for sync-123 from platform ")
        records = async_export.records

        expect(records.length).to eq(total_records)
        expect(records).to include(*page1_records, *page2_records)
      end
    end
  end

  describe '#get_page_data' do
    let(:connector) { instance_double(Sharepoint::Connector) }
    let(:mock_result) { { 'total' => 100, 'records' => [{ id: 1 }, { id: 2 }] } }
    let(:page_params) { { sync_id: 'sync-123', status: 'failed', page: 1, per_page: 300 } }

    before do
      allow(Sharepoint::Connector).to receive(:new).with(id: params[:connector_id]).and_return(connector)
      allow(connector).to receive(:sync_details).with(page_params).and_return(mock_result)
    end

    it 'initializes the connector and calls sync_details' do
      expect(Sharepoint::Connector).to receive(:new).with(id: params[:connector_id]).and_return(connector)
      expect(connector).to receive(:sync_details).with(page_params).and_return(mock_result)
      async_export.send(:get_page_data, 1)
    end

    it 'returns the total count and records array' do
      data = async_export.send(:get_page_data, 1)
      expect(data['total']).to eq(100)
      expect(data['records']).to eq([{ id: 1 }, { id: 2 }])
    end
  end

  describe '#send_csv_in_mail' do
    let(:start_time) { 'start_time' }
    before do
      allow(Sharepoint::Export::CsvGenerator).to receive(:filename).and_return('test_file.csv')
      allow(async_export).to receive(:sync_start_time).and_return(start_time)
      allow(Sharepoint::Export::CsvGenerator).to receive(:generate_csv).and_return('csv_content')
      allow(async_export).to receive(:records).and_return(['record1'])
    end

    it 'calls UserNotifier with success status and content' do
      expected_params = {
        status: 'success',
        user_id: params[:user_id],
        filename: 'test_file.csv',
        csv_content: 'csv_content',
        sync_start_time: start_time
      }
      expect(UserNotifier).to receive(:send_with_sidekiq).with(:sharepoint_log_export, hash_including(expected_params))
      async_export.send_csv_in_mail
    end
  end
  describe '#send_error_notification_email' do
    let(:start_time) { 'start_time' }
    it 'calls UserNotifier with failed status' do
      allow(async_export).to receive(:sync_start_time).and_return(start_time)
      expected_params = {
        status: 'failed',
        user_id: params[:user_id],
        sync_start_time: start_time
      }
      expect(UserNotifier).to receive(:send_with_sidekiq).with(:sharepoint_log_export, hash_including(expected_params))
      async_export.send_error_notification_email
    end
  end
end
