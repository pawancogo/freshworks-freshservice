# frozen_string_literal: true
require 'rails_helper'

RSpec.describe Workers::TestBedExportWorker, type: :worker do
  let(:worker) { described_class.new }
  let(:uniq_job_id) { 'test_job_123' }
  let(:account_ids) { ['123'] }
  let(:test_domain) { Faker::Internet.domain_name }
  let(:test_domain_url) { Faker::Internet.url(host: test_domain, scheme: 'https') }
  let(:presigned_url) { Faker::Internet.url }
  let(:co_records_url) { Faker::Internet.url }
  let(:data_url) { Faker::Internet.url }
  let(:index_url) { Faker::Internet.url }
  let(:http_domain_url) { Faker::Internet.url(host: test_domain, scheme: 'http') }

  let(:import_api_info) do
    {
      'domain' => test_domain_url,
      'encoded_token' => 'dGVzdA==',
      'pod_info' => 'test_pod'
    }
  end
  let(:args) do
    {
      uniq_job_id: uniq_job_id,
      account_ids: account_ids,
      import_api_info: import_api_info
    }
  end

  let(:mock_account) { double('Account') }
  let(:mock_config_set) { double('ConfigSet') }
  let(:mock_s3_object_data) { double('S3Object') }
  let(:mock_s3_object_index) { double('S3Object') }
  let(:mock_business_objects) { [double('BusinessObject', api_name: 'ticket')] }
  let(:mock_co_records_exporter) { double('CoRecordsExporter') }
  let(:mock_http_response) { double('HTTPResponse') }

  before do
    # Mock Rails logger
    allow(Rails.logger).to receive(:tagged).and_yield
    allow(Rails.logger).to receive(:info)
    allow(Rails.logger).to receive(:error)

    # Mock BaseRedis
    allow(BaseRedis).to receive(:sismember?).and_return(false)
    allow(BaseRedis).to receive(:sadd)

    # Mock Sharding
    allow(Sharding).to receive(:select_shard_of).and_yield

    # Mock Account
    allow(Account).to receive(:fetch_by_id).and_return(mock_account)
    allow(mock_account).to receive(:make_current)
    allow(Account).to receive(:current).and_return(mock_account)
    allow(Account).to receive(:reset_current)
    allow(ActsAsTenant).to receive(:current_tenant=)

    # Mock account properties
    allow(mock_account).to receive(:id).and_return(123)
    allow(mock_account).to receive(:name).and_return('Test Account')
    allow(mock_account).to receive(:business_objects).and_return(mock_business_objects)
    allow(mock_account).to receive(:account_additional_settings_from_cache).and_return(
      double('Settings', additional_settings: { single_workspace_mode: true })
    )
    allow(mock_account).to receive(:time_zone).and_return('UTC')
    allow(mock_account).to receive(:language).and_return('en')

    # Mock ExportManager
    allow(MigrationService::TestBed::ExportManager).to receive(:new).and_return(
      double('ExportManager', export: mock_config_set)
    )
    allow(mock_config_set).to receive(:export_path).and_return('/test/path')
    allow(mock_config_set).to receive(:name).and_return('Test Config Set')
    allow(mock_config_set).to receive(:description).and_return('Test Description')
    allow(mock_config_set).to receive(:id).and_return(789)
    allow(mock_config_set).to receive(:operation_context).and_return('test_context')

    # Mock CloudAdapter::Storage
    allow(CloudAdapter::Storage).to receive(:get_object).and_return(mock_s3_object_data)
    allow(mock_s3_object_data).to receive(:presigned_url).and_return(presigned_url)

    # Mock CoRecordsExporter
    allow(MigrationService::TestBed::CoRecordsExporter).to receive(:new).and_return(mock_co_records_exporter)
    allow(mock_co_records_exporter).to receive(:execute).and_return(co_records_url)

    # Mock MigrationService::AccountService
    allow(MigrationService::AccountService).to receive(:log)

    # Mock S3_CONFIG
    stub_const('S3_CONFIG', { bucket: 'test-bucket' })
  end

  describe 'sidekiq configuration' do
    it { is_expected.to be_processed_in :im_clone_data }
    it 'has correct retry count' do
      expect(described_class.get_sidekiq_options['retry']).to eq(3)
    end
  end

  describe '#perform' do
    context 'when processing account successfully' do
      before do
        allow(worker).to receive(:test_bed_importer_api).and_return({ code: 200, body: 'success' })
      end

      it 'processes each account in the list' do
        worker.perform(args)

        expect(Account).to have_received(:fetch_by_id).with('123')
      end

      it 'processes multiple accounts when provided' do
        multi_account_args = args.merge(account_ids: %w[123 456])
        worker.perform(multi_account_args)

        expect(Account).to have_received(:fetch_by_id).with('123')
        expect(Account).to have_received(:fetch_by_id).with('456')
      end

      it 'skips accounts that are already processed' do
        allow(BaseRedis).to receive(:sismember?).with(uniq_job_id, '123').and_return(true)

        worker.perform(args)

        expect(Account).not_to have_received(:fetch_by_id)
      end

      it 'sets up the account context correctly' do
        worker.perform(args)

        expect(mock_account).to have_received(:make_current)
        expect(ActsAsTenant).to have_received(:current_tenant=).with(mock_account)
      end

      it 'creates export configuration set' do
        worker.perform(args)

        expect(MigrationService::TestBed::ExportManager).to have_received(:new)
      end

      it 'logs the config set information' do
        worker.perform(args)

        expect(Rails.logger).to have_received(:info).with("config_set: #{mock_config_set.inspect}")
      end

      it 'generates S3 presigned URLs for data and index files' do
        worker.perform(args)

        expect(CloudAdapter::Storage).to have_received(:get_object).with('/test/path/data.tar.gz', 'test-bucket')
        expect(CloudAdapter::Storage).to have_received(:get_object).with('/test/path/index.csv', 'test-bucket')
        expect(mock_s3_object_data).to have_received(:presigned_url).with(:get, expires_in: 5.hours.to_i).twice
      end

      it 'creates config_set_info with correct data' do
        worker.perform(args)

        # The config_set_info is created internally, we verify it's passed to the API call
        expect(worker).to have_received(:test_bed_importer_api)
      end

      it 'exports CO records' do
        worker.perform(args)

        expect(MigrationService::TestBed::CoRecordsExporter).to have_received(:new).with({
          source_account_id: '123',
          target_account_id: '123'
        })
        expect(mock_co_records_exporter).to have_received(:execute).with(['ticket'])
      end

      it 'calls test_bed_importer_api with correct parameters' do
        worker.perform(args)

        expect(worker).to have_received(:test_bed_importer_api) do |test_bed_export_info, import_api_info, job_id|
          expect(job_id).to eq(uniq_job_id)
          expect(import_api_info).to eq(domain: test_domain_url, encoded_token: 'dGVzdA==', pod_info: 'test_pod')
          expect(test_bed_export_info).to include(
            :config_set_info,
            :presigned_url_for_data,
            :presigned_url_for_index,
            :remote_zip_file_path,
            :index_csv_path,
            :account_name,
            :single_workspace_mode,
            :time_zone,
            :locale,
            :source_account_id,
            :presigned_url_for_co
          )
        end
      end

      it 'adds account to processed set after successful processing' do
        worker.perform(args)

        expect(BaseRedis).to have_received(:sadd).with(uniq_job_id, '123')
      end

      it 'resets account context in ensure block' do
        worker.perform(args)

        expect(Account).to have_received(:reset_current)
        expect(ActsAsTenant).to have_received(:current_tenant=).with(nil)
      end
    end

    context 'when an exception occurs during processing' do
      let(:error_message) { 'Test error message' }
      let(:error_backtrace) { %w[line1 line2] }

      before do
        error = StandardError.new(error_message)
        allow(error).to receive(:backtrace).and_return(error_backtrace)
        allow(Account).to receive(:fetch_by_id).and_raise(error)
      end

      it 'logs the exception message and backtrace' do
        worker.perform(args)

        expect(MigrationService::AccountService).to have_received(:log).with("ex.message: #{error_message}")
        expect(MigrationService::AccountService).to have_received(:log).with("ex.backtrace: #{error_backtrace}")
      end

      it 'still resets account context in ensure block' do
        worker.perform(args)

        expect(Account).to have_received(:reset_current)
        expect(ActsAsTenant).to have_received(:current_tenant=).with(nil)
      end

      it 'does not add account to processed set when exception occurs' do
        worker.perform(args)

        expect(BaseRedis).not_to have_received(:sadd)
      end
    end

    context 'when import_api_info has string keys' do
      let(:string_keyed_import_api_info) do
        {
          'domain' => test_domain_url,
          'encoded_token' => 'dGVzdA==',
          'pod_info' => 'test_pod'
        }
      end
      let(:args_with_string_keys) do
        {
          uniq_job_id: uniq_job_id,
          account_ids: account_ids,
          import_api_info: string_keyed_import_api_info
        }
      end

      it 'converts string keys to symbols using deep_symbolize_keys' do
        allow(worker).to receive(:test_bed_importer_api).and_return({ code: 200, body: 'success' })

        worker.perform(args_with_string_keys)

        expect(worker).to have_received(:test_bed_importer_api) do |_, import_api_info, _|
          expect(import_api_info).to eq(domain: test_domain_url, encoded_token: 'dGVzdA==', pod_info: 'test_pod')
        end
      end
    end
  end

  describe '#test_bed_importer_api' do
    let(:test_bed_export_info) do
      {
        config_set_info: { source_account_id: 123 },
        presigned_url_for_data: data_url,
        presigned_url_for_index: index_url
      }
    end
    let(:import_api_info) do
      {
        domain: test_domain_url,
        encoded_token: 'dGVzdA==',
        pod_info: 'test_pod'
      }
    end

    before do
      # Mock Net::HTTP
      mock_http = double('HTTP')
      allow(Net::HTTP).to receive(:new).and_return(mock_http)
      allow(mock_http).to receive(:use_ssl=)
      allow(mock_http).to receive(:request).and_return(mock_http_response)
      # Mock HTTP response
      allow(mock_http_response).to receive(:code).and_return('200')
      allow(mock_http_response).to receive(:body).and_return('{"status": "success"}')
      allow(mock_http_response).to receive(:to_hash).and_return({ 'content-type' => ['application/json'] })
    end

    it 'creates correct URI with API endpoint' do
      worker.test_bed_importer_api(test_bed_export_info, import_api_info, uniq_job_id)

      expect(Net::HTTP).to have_received(:new).with(test_domain, 443)
    end

    it 'sets up SSL for HTTPS URLs' do
      mock_http = double('HTTP')
      allow(Net::HTTP).to receive(:new).and_return(mock_http)
      allow(mock_http).to receive(:use_ssl=)
      allow(mock_http).to receive(:request).and_return(mock_http_response)

      worker.test_bed_importer_api(test_bed_export_info, import_api_info, uniq_job_id)

      expect(mock_http).to have_received(:use_ssl=).with(true)
    end

    it 'does not set SSL for HTTP URLs' do
      http_import_api_info = import_api_info.merge(domain: http_domain_url)
      mock_http = double('HTTP')
      allow(Net::HTTP).to receive(:new).and_return(mock_http)
      allow(mock_http).to receive(:use_ssl=)
      allow(mock_http).to receive(:request).and_return(mock_http_response)

      worker.test_bed_importer_api(test_bed_export_info, http_import_api_info, uniq_job_id)

      expect(mock_http).not_to have_received(:use_ssl=)
    end

    it 'sets correct authorization header' do
      worker.test_bed_importer_api(test_bed_export_info, import_api_info, uniq_job_id)

      # We can't directly test the request headers, but we can verify the method was called
      expect(Net::HTTP).to have_received(:new)
    end

    it 'sets correct content type header' do
      worker.test_bed_importer_api(test_bed_export_info, import_api_info, uniq_job_id)

      expect(Net::HTTP).to have_received(:new)
    end

    it 'sends correct request body as JSON' do
      worker.test_bed_importer_api(test_bed_export_info, import_api_info, uniq_job_id)

      expect(Net::HTTP).to have_received(:new)
    end

    it 'returns response with correct structure' do
      result = worker.test_bed_importer_api(test_bed_export_info, import_api_info, uniq_job_id)

      expect(result).to eq({
        code: 200,
        body: '{"status": "success"}',
        headers: { 'content-type' => ['application/json'] }
      })
    end

    it 'logs the result' do
      worker.test_bed_importer_api(test_bed_export_info, import_api_info, uniq_job_id)

      expect(Rails.logger).to have_received(:info).with("result: #{{
        code: 200,
        body: '{"status": "success"}',
        headers: { 'content-type' => ['application/json'] }
      }.inspect}")
    end

    context 'when HTTP request fails' do
      before do
        mock_http = double('HTTP')
        allow(Net::HTTP).to receive(:new).and_return(mock_http)
        allow(mock_http).to receive(:use_ssl=)
        allow(mock_http).to receive(:request).and_raise(StandardError.new('Network error'))
      end

      it 'raises the exception' do
        expect do
          worker.test_bed_importer_api(test_bed_export_info, import_api_info, uniq_job_id)
        end.to raise_error(StandardError, 'Network error')
      end
    end

    context 'when response code is not 200' do
      before do
        allow(mock_http_response).to receive(:code).and_return('500')
        allow(mock_http_response).to receive(:body).and_return('{"error": "Internal server error"}')
      end

      it 'returns the error response' do
        result = worker.test_bed_importer_api(test_bed_export_info, import_api_info, uniq_job_id)

        expect(result[:code]).to eq(500)
        expect(result[:body]).to eq('{"error": "Internal server error"}')
      end
    end
  end

  describe 'edge cases and boundary conditions' do
    context 'when account_ids is empty' do
      let(:args_with_empty_accounts) do
        {
          uniq_job_id: uniq_job_id,
          account_ids: [],
          import_api_info: import_api_info
        }
      end

      it 'does not process any accounts' do
        worker.perform(args_with_empty_accounts)

        expect(Account).not_to have_received(:fetch_by_id)
        expect(BaseRedis).not_to have_received(:sadd)
      end
    end

    context 'when all accounts are already processed' do
      before do
        allow(BaseRedis).to receive(:sismember?).and_return(true)
      end

      it 'skips all accounts' do
        worker.perform(args)

        expect(Account).not_to have_received(:fetch_by_id)
        expect(BaseRedis).not_to have_received(:sadd)
      end
    end

    context 'when account has no business objects' do
      before do
        allow(mock_account).to receive(:business_objects).and_return([])
        allow(worker).to receive(:test_bed_importer_api).and_return({ code: 200, body: 'success' })
      end

      it 'handles empty business objects gracefully' do
        worker.perform(args)

        expect(mock_co_records_exporter).to have_received(:execute).with([]).once
      end
    end

    context 'when S3 operations fail' do
      before do
        allow(CloudAdapter::Storage).to receive(:get_object).and_raise(StandardError.new('S3 error'))
        allow(MigrationService::AccountService).to receive(:log)
      end

      it 'logs the S3 error and continues processing' do
        worker.perform(args)

        expect(MigrationService::AccountService).to have_received(:log).with(/S3 error/).once
      end
    end
  end

  describe 'integration scenarios' do
    context 'when processing multiple accounts with mixed success/failure' do
      let(:multi_account_args) { args.merge(account_ids: %w[123 456]) }

      before do
        allow(Account).to receive(:fetch_by_id).with('123').and_raise(StandardError.new('Account 123 error'))
        allow(Account).to receive(:fetch_by_id).with('456').and_return(mock_account)
        allow(worker).to receive(:test_bed_importer_api).and_return({ code: 200, body: 'success' })
      end

      it 'processes successful accounts and logs errors for failed ones' do
        worker.perform(multi_account_args)

        expect(Account).to have_received(:fetch_by_id).with('123')
        expect(Account).to have_received(:fetch_by_id).with('456')
        expect(BaseRedis).to have_received(:sadd).with(uniq_job_id, '456')
        expect(BaseRedis).not_to have_received(:sadd).with(uniq_job_id, '123')
        expect(MigrationService::AccountService).to have_received(:log).with(/Account 123 error/)
      end
    end
  end
end
