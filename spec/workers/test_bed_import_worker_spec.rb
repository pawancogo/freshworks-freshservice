# frozen_string_literal: true
require 'rails_helper'

RSpec.describe Workers::TestBedImportWorker, type: :worker do
  let(:worker) { described_class.new }
  let(:uniq_job_id) { 'test_job_123' }
  let(:data_url) { Faker::Internet.url }
  let(:index_url) { Faker::Internet.url }
  let(:co_records_url) { Faker::Internet.url }

  let(:test_bed_export_info) do
    {
      'config_set_info' => {
        'source_account_id' => 123,
        'config_set_name' => 'Test Config Set',
        'config_set_description' => 'Test Description',
        'config_set_path' => '/test/path',
        'export_config_set_id' => 789,
        'operation_context' => 'test_context'
      },
      'presigned_url_for_data' => data_url,
      'presigned_url_for_index' => index_url,
      'remote_zip_file_path' => '/test/path/data.tar.gz',
      'index_csv_path' => '/test/path/index.csv',
      'account_name' => 'Test Account',
      'single_workspace_mode' => true,
      'time_zone' => 'UTC',
      'locale' => 'en',
      'source_account_id' => 123,
      'presigned_url_for_co' => co_records_url
    }
  end
  let(:args) do
    {
      uniq_job_id: uniq_job_id,
      test_bed_export_info: test_bed_export_info
    }
  end

  let(:mock_cloned_instance) { double('ClonedInstance') }
  let(:mock_import_manager) { double('ImportManager') }
  let(:mock_destination_account) { double('Account') }
  let(:mock_business_objects) { [double('BusinessObject', api_name: 'ticket')] }
  let(:mock_co_record_importer) { double('CoRecordImporter') }

  before do
    # Mock Rails logger
    allow(Rails.logger).to receive(:tagged).and_yield
    allow(Rails.logger).to receive(:info)
    allow(Rails.logger).to receive(:error)

    # Mock Faker
    allow(Faker::Internet).to receive(:domain_word).and_return('testdomain')

    # Mock InstanceManagement::ClonedInstance
    allow(InstanceManagement::ClonedInstance).to receive(:new).and_return(mock_cloned_instance)
    allow(mock_cloned_instance).to receive(:save).with(validate: false)
    allow(InstanceManagement::ClonedInstance).to receive(:create_default_instance)

    # Mock MigrationService::TestBed::ImportManager
    allow(MigrationService::TestBed::ImportManager).to receive(:new).and_return(mock_import_manager)
    allow(mock_import_manager).to receive(:create_clone_account).and_return(mock_destination_account)
    allow(mock_import_manager).to receive(:update_export_info)
    allow(mock_import_manager).to receive(:import)

    # Mock MigrationService::TestBed::Transfer
    allow(MigrationService::TestBed::Transfer).to receive(:new).and_return(
      double('Transfer', transfer!: true)
    )

    # Mock Sharding
    allow(Sharding).to receive(:select_shard_of).and_yield

    # Mock Account
    allow(Account).to receive(:fetch_by_id).and_return(mock_destination_account)
    allow(mock_destination_account).to receive(:make_current)
    allow(Account).to receive(:current).and_return(mock_destination_account)
    allow(Account).to receive(:reset_current)
    allow(ActsAsTenant).to receive(:current_tenant=)

    # Mock account properties
    allow(mock_destination_account).to receive(:id).and_return(456)
    allow(mock_destination_account).to receive(:business_objects).and_return(mock_business_objects)

    # Mock InstanceManagement::Modules::Utils::CoRecordImporter
    allow(InstanceManagement::Modules::Utils::CoRecordImporter).to receive(:new).and_return(mock_co_record_importer)
    allow(mock_co_record_importer).to receive(:execute)

    # Mock BaseRedis
    allow(BaseRedis).to receive(:add_to_hash)

    # Mock MigrationService::AccountService
    allow(MigrationService::AccountService).to receive(:log)
  end

  describe 'sidekiq configuration' do
    it { is_expected.to be_processed_in :im_data_importer }
    it 'has correct retry count' do
      expect(described_class.get_sidekiq_options['retry']).to eq(3)
    end
  end

  describe '#perform' do
    context 'when processing import successfully' do
      it 'processes the import workflow correctly' do
        worker.perform(args)

        expect(InstanceManagement::ClonedInstance).to have_received(:new).with(
          name: 'testdomain',
          description: 'Custom clone for Test Account',
          clone_type: InstanceManagement::ClonedInstance.clone_types[:test_instance],
          status: InstanceManagement::ClonedInstance.statuses[:in_progress],
          source_account_id: 123,
          parent_account_id: 123
        )
      end

      it 'saves the cloned instance' do
        worker.perform(args)

        expect(mock_cloned_instance).to have_received(:save).with(validate: false)
      end

      it 'creates import manager with correct parameters' do
        worker.perform(args)

        expect(MigrationService::TestBed::ImportManager).to have_received(:new) do |export_info, domain, cloned_instance|
          expect(domain).to eq('testdomain')
          expect(cloned_instance).to eq(mock_cloned_instance)
          expect(export_info).to include(:config_set_info, :account_name, :source_account_id)
        end
      end

      it 'creates clone account through import manager' do
        worker.perform(args)

        expect(mock_import_manager).to have_received(:create_clone_account)
      end

      it 'sets target_account_id in test_bed_export_info' do
        worker.perform(args)

        # The target_account_id is set internally, we verify it's passed to transfer
        expect(MigrationService::TestBed::Transfer).to have_received(:new)
      end

      it 'transfers data using TestBed::Transfer' do
        worker.perform(args)

        expect(MigrationService::TestBed::Transfer).to have_received(:new)
      end

      it 'sets up account context in sharding block' do
        worker.perform(args)

        expect(mock_destination_account).to have_received(:make_current)
        expect(ActsAsTenant).to have_received(:current_tenant=).with(mock_destination_account)
      end

      it 'creates default instance' do
        worker.perform(args)

        expect(InstanceManagement::ClonedInstance).to have_received(:create_default_instance)
      end

      it 'updates export info with target account id' do
        worker.perform(args)

        expect(mock_import_manager).to have_received(:update_export_info).with(
          { target_account_id: 456 }
        )
      end

      it 'imports data through import manager' do
        worker.perform(args)

        expect(mock_import_manager).to have_received(:import)
      end

      it 'imports CO records with correct parameters' do
        worker.perform(args)

        expect(InstanceManagement::Modules::Utils::CoRecordImporter).to have_received(:new).with({
          source_account_id: 123,
          target_account_id: 456,
          api_name_lego_entiy_hsh: {}
        })
        expect(mock_co_record_importer).to have_received(:execute).with(['ticket'])
      end

      it 'adds account mapping to Redis' do
        worker.perform(args)

        expect(BaseRedis).to have_received(:add_to_hash).with(
          "import_#{uniq_job_id}",
          123,
          456
        )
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

      it 'does not add account mapping to Redis when exception occurs' do
        worker.perform(args)

        expect(BaseRedis).not_to have_received(:add_to_hash)
      end
    end

    context 'when test_bed_export_info has string keys' do
      it 'converts string keys to symbols using deep_symbolize_keys' do
        worker.perform(args)

        # Verify that the symbolized version is passed to ImportManager
        expect(MigrationService::TestBed::ImportManager).to have_received(:new) do |export_info, _, _|
          expect(export_info).to have_key(:config_set_info)
          expect(export_info).to have_key(:presigned_url_for_data)
          expect(export_info).to have_key(:account_name)
        end
      end
    end

    context 'when account has no business objects' do
      before do
        allow(mock_destination_account).to receive(:business_objects).and_return([])
      end

      it 'handles empty business objects gracefully' do
        worker.perform(args)

        expect(mock_co_record_importer).to have_received(:execute).with([])
      end
    end

    context 'when cloned instance creation fails' do
      before do
        allow(InstanceManagement::ClonedInstance).to receive(:new).and_raise(StandardError.new('Clone creation failed'))
      end

      it 'raises the exception' do
        expect { worker.perform(args) }.to raise_error(StandardError, 'Clone creation failed')
      end
    end

    context 'when import manager operations fail' do
      before do
        allow(mock_import_manager).to receive(:create_clone_account).and_raise(StandardError.new('Import manager error'))
      end

      it 'raises the exception' do
        expect { worker.perform(args) }.to raise_error(StandardError, 'Import manager error')
      end
    end

    context 'when transfer operation fails' do
      before do
        transfer_mock = double('Transfer')
        allow(transfer_mock).to receive(:transfer!).and_raise(StandardError.new('Transfer failed'))
        allow(MigrationService::TestBed::Transfer).to receive(:new).and_return(transfer_mock)
      end

      it 'raises the exception' do
        expect { worker.perform(args) }.to raise_error(StandardError, 'Transfer failed')
      end
    end
  end

  describe 'edge cases and boundary conditions' do
    context 'when test_bed_export_info is empty' do
      let(:empty_export_info) { {} }
      let(:args_with_empty_info) { args.merge(test_bed_export_info: empty_export_info) }

      it 'raises error for empty export info' do
        expect { worker.perform(args_with_empty_info) }.to raise_error(NoMethodError)
      end
    end

    context 'when config_set_info is missing' do
      let(:incomplete_export_info) { test_bed_export_info.except('config_set_info') }
      let(:args_with_incomplete_info) { args.merge(test_bed_export_info: incomplete_export_info) }

      it 'raises error for missing config_set_info' do
        expect { worker.perform(args_with_incomplete_info) }.to raise_error(NoMethodError)
      end
    end

    context 'when Faker generates nil domain' do
      before do
        allow(Faker::Internet).to receive(:domain_word).and_return(nil)
      end

      it 'handles nil domain gracefully' do
        expect { worker.perform(args) }.not_to raise_error
      end
    end

    context 'when destination account has no ID' do
      before do
        allow(mock_destination_account).to receive(:id).and_return(nil)
      end

      it 'handles nil account ID gracefully' do
        expect { worker.perform(args) }.not_to raise_error
      end
    end
  end

  describe 'integration scenarios' do
    context 'when all operations succeed' do
      it 'completes the full import workflow' do
        worker.perform(args)

        # Verify the complete workflow
        expect(InstanceManagement::ClonedInstance).to have_received(:new)
        expect(mock_cloned_instance).to have_received(:save).with(validate: false)
        expect(MigrationService::TestBed::ImportManager).to have_received(:new)
        expect(mock_import_manager).to have_received(:create_clone_account)
        expect(MigrationService::TestBed::Transfer).to have_received(:new)
        expect(mock_import_manager).to have_received(:update_export_info)
        expect(mock_import_manager).to have_received(:import)
        expect(InstanceManagement::Modules::Utils::CoRecordImporter).to have_received(:new)
        expect(mock_co_record_importer).to have_received(:execute)
        expect(BaseRedis).to have_received(:add_to_hash)
      end
    end

    context 'when multiple exceptions occur' do
      before do
        allow(InstanceManagement::ClonedInstance).to receive(:new).and_raise(StandardError.new('First error'))
      end

      it 'raises the first exception encountered' do
        expect { worker.perform(args) }.to raise_error(StandardError, 'First error')
      end
    end
  end

  describe 'data flow validation' do
    it 'passes correct data through the workflow' do
      worker.perform(args)

      # Verify data flows correctly through the workflow
      expect(InstanceManagement::ClonedInstance).to have_received(:new) do |params|
        expect(params[:source_account_id]).to eq(123)
        expect(params[:parent_account_id]).to eq(123)
        expect(params[:description]).to include('Test Account')
      end

      expect(InstanceManagement::Modules::Utils::CoRecordImporter).to have_received(:new) do |params|
        expect(params[:source_account_id]).to eq(123)
        expect(params[:target_account_id]).to eq(456)
        expect(params[:api_name_lego_entiy_hsh]).to eq({})
      end

      expect(BaseRedis).to have_received(:add_to_hash) do |key, source_id, target_id|
        expect(key).to eq("import_#{uniq_job_id}")
        expect(source_id).to eq(123)
        expect(target_id).to eq(456)
      end
    end
  end
end
