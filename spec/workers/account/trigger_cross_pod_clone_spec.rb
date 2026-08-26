# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Account::TriggerCrossPodClone, type: :worker do

  let(:worker) { Account::TriggerCrossPodClone.new }
  let(:source_account_id) { 12345 }
  let(:notify_to) { 'admin@example.com' }
  let(:source_domain) { 'test-account.example.com' }
  let(:source_region) { 'us-east' }
  let(:export_config_set_id) { 67890 }

  let(:args) do
    {
      source_account_id: source_account_id,
      notify_to: notify_to,
      source_domain: source_domain,
      source_region: source_region,
      export_config_set_id: export_config_set_id
    }
  end

  it 'calls method #set_shard_status_not_found' do
    allow(worker).to receive(:set_shard_status_not_found)
    worker.perform({})
    expect(worker).to have_received(:set_shard_status_not_found)
  end

  describe '#perform' do
    context 'when execution is successful' do
      it 'should execute within latest shard selection' do
        allow(worker).to receive(:create_account)
        allow(worker).to receive(:import_data)
        expect(Sharding).to receive(:select_latest_shard).and_yield

        worker.perform(args)
      end

      it 'should call create_account and import_data' do
        allow(Sharding).to receive(:select_latest_shard).and_yield
        expect(worker).to receive(:create_account).with(args)
        expect(worker).to receive(:import_data).with(args)

        worker.perform(args)
      end

      it 'should reset account, user, and workspace in ensure block' do
        allow(Sharding).to receive(:select_latest_shard).and_yield
        allow(worker).to receive(:create_account)
        allow(worker).to receive(:import_data)

        expect(Account).to receive(:reset_current)
        expect(User).to receive(:reset_current)
        expect(Workspace).to receive(:reset_current)

        worker.perform(args)
      end
    end

    context 'when an error occurs' do
      let(:error_message) { 'Test error occurred' }
      let(:error) { StandardError.new(error_message) }

      before do
        allow(Sharding).to receive(:select_latest_shard).and_yield
        allow(worker).to receive(:create_account).and_raise(error)
        allow(worker).to receive(:set_shard_status_not_found)
        allow(SandboxNotifier).to receive_message_chain(:send_mail, :deliver_custom)
        allow(Rails.logger).to receive(:error)
      end

      it 'should handle errors gracefully' do
        expect { worker.perform(args) }.not_to raise_error
        expect(worker).to have_received(:set_shard_status_not_found)
      end

      it 'should send failure notification email' do
        mock_mailer = double('Mailer')
        expect(SandboxNotifier).to receive(:send_mail).and_return(mock_mailer)
        expect(mock_mailer).to receive(:deliver_custom)

        worker.perform(args)
      end

      it 'should still reset in ensure block after error' do
        expect(Account).to receive(:reset_current)
        expect(User).to receive(:reset_current)
        expect(Workspace).to receive(:reset_current)

        worker.perform(args)
      end
    end
  end

  describe '#create_account' do
    let(:mock_cloned_instance) { double('ClonedInstance', id: 555) }
    let(:mock_instance_creator) { double('InstanceCreator') }
    let(:mock_account) { double('Account', id: 999) }

    before do
      allow(InstanceManagement::ClonedInstance).to receive(:upsert)
      allow(InstanceManagement::ClonedInstance).to receive(:find_by).and_return(mock_cloned_instance)
      allow(InstanceManagement::InstanceCreator).to receive(:new).and_return(mock_instance_creator)
      allow(mock_instance_creator).to receive(:create_clone_account).and_return(mock_account)
      allow(I18n).to receive(:t).and_return('Test Translation')
    end

    it 'should upsert a new ClonedInstance' do
      expect(InstanceManagement::ClonedInstance).to receive(:upsert)

      worker.send(:create_account, args)
    end

    it 'should find the cloned instance by cloned_account_id' do
      expect(InstanceManagement::ClonedInstance).to receive(:find_by).with(cloned_account_id: source_account_id)

      worker.send(:create_account, args)
    end

    it 'should create clone account using InstanceCreator' do
      expect(InstanceManagement::InstanceCreator).to receive(:new).and_return(mock_instance_creator)
      expect(mock_instance_creator).to receive(:create_clone_account)

      worker.send(:create_account, args)
    end

    it 'should add cloned_instance_id to args' do
      worker.send(:create_account, args)
      expect(args[:cloned_instance_id]).to eq(555)
    end

    context 'when source_account_meta is present' do
      let(:source_account_meta) { { 'key1' => 'value1', 'key2' => 'value2' } }
      let(:args_with_meta) { args.merge(source_account_meta: source_account_meta) }
      let(:expected_redis_key) { 'IM_CROSS_POD_EXTRA_META:999' }

      before do
        allow($redis_others).to receive(:set)
        allow($redis_others).to receive(:expire)
        allow(Rails.logger).to receive(:info)
      end

      it 'should store source account meta in Redis with correct key and expiration' do
        expect($redis_others).to receive(:set).with(expected_redis_key, source_account_meta.to_json)
        expect($redis_others).to receive(:expire).with(expected_redis_key, 7.days.to_i)

        worker.send(:create_account, args_with_meta)
      end

      it 'should log the storage operation' do
        expected_log_message = "Storing source account meta for cross pod clone account_id: 999, source_account_meta: #{source_account_meta}"
        expect(Rails.logger).to receive(:info).with(expected_log_message)

        worker.send(:create_account, args_with_meta)
      end
    end

    context 'when source_account_meta is blank' do
      let(:args_without_meta) { args.merge(source_account_meta: nil) }

      before do
        allow($redis_others).to receive(:set)
        allow($redis_others).to receive(:expire)
        allow(Rails.logger).to receive(:info)
      end

      it 'should not store anything in Redis when source_account_meta is blank' do
        expect($redis_others).not_to receive(:set)
        expect($redis_others).not_to receive(:expire)

        worker.send(:create_account, args_without_meta)
      end

      it 'should not log storage operation when source_account_meta is blank' do
        expect(Rails.logger).not_to receive(:info).with(/Storing source account meta/)

        worker.send(:create_account, args_without_meta)
      end
    end
  end

  describe '#import_data' do
    let(:mock_config_set) { double('ConfigSet', id: export_config_set_id, export_path: 'test/path', name: 'Test Config Set') }
    let(:mock_data_import_worker) { double('DataImportWorker') }
    let(:mock_account) { double('Account', id: 999) }
    let(:mock_cloned_instance) { double('ClonedInstance', id: 555) }

    before do
      allow(Account).to receive(:current).and_return(mock_account)
      allow(InstanceManagement::ConfigSet).to receive(:new).and_return(mock_config_set)
      allow(worker).to receive(:move_files_to_local_pod)
      allow(InstanceManagement::DataImportWorker).to receive(:new).and_return(mock_data_import_worker)
      allow(mock_data_import_worker).to receive(:perform)
      allow(worker).to receive(:cloned_instance).and_return(mock_cloned_instance)
    end

    it 'should create a new ConfigSet' do
      expect(InstanceManagement::ConfigSet).to receive(:new)

      worker.send(:import_data, args)
    end

    it 'should call move_files_to_local_pod' do
      expect(worker).to receive(:move_files_to_local_pod).with(mock_config_set)

      worker.send(:import_data, args)
    end

    it 'should create and perform DataImportWorker' do
      expect(InstanceManagement::DataImportWorker).to receive(:new).and_return(mock_data_import_worker)
      expect(mock_data_import_worker).to receive(:perform)

      worker.send(:import_data, args)
    end
  end

  describe 'inheritance and configuration' do
    it 'should inherit from BaseWorker' do
      expect(Account::TriggerCrossPodClone.superclass).to eq(BaseWorker)
    end

    it 'should include StorageHelper module' do
      expect(Account::TriggerCrossPodClone.included_modules).to include(InstanceManagement::Core::Helpers::StorageHelper)
    end
  end
end
