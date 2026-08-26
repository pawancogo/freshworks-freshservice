# frozen_string_literal: true
require 'spec_helper'

RSpec.describe InstanceManagement::DataImportWorker, type: :worker, instance_management: true do
  describe 'detached_clone_request if block validation' do
    let(:worker) { described_class.new }
    let(:account) { Account.current }
    let(:user) { User.first }
    let(:cloned_instance) { Account.current.current_instance || FactoryBot.create(:cloned_instance, name: 'Test Instance', status: 'in_progress', source_account_id: account.id, cloned_account_id: account.id) }
    let(:args) do
      {
        cloned_instance_id: cloned_instance.id,
        target_account_id: account.id,
        current_user_email: user.email,
        source_account_id: account.id,
        export_config_set_id: 123,
        config_set_path: '/test/path',
        config_set_name: 'Test Config Set',
        workspace_api_name: 'global'
      }
    end

    before do
      # Mock only the necessary dependencies, use real Account and User
      allow(account).to receive(:make_current).and_return(account)
      allow(user).to receive(:make_current).and_return(user)
      allow(account.users).to receive(:find_by).with(email: user.email).and_return(user)

      # Mock DataImporter using class-level stub
      data_importer_mock = double('DataImporter')
      allow(data_importer_mock).to receive(:perform_with_retry).and_return(true)
      allow(InstanceManagement::Core::DataImporter).to receive(:new).and_return(data_importer_mock)

      allow(account).to receive(:safe_send).with(:handle_im_cloned_account, anything)
    end

    context 'when detached_clone_request is true' do
      before do
        cloned_instance.additional_data = { 'detached_clone' => true, 'cross_pod' => false, 'source_region' => 'us' }
        cloned_instance.save!
      end

      it 'should execute the if block: remove detached_clone key and save' do
        # Execute the worker first
        worker.perform(args)

        # Reload to get the updated data from database
        cloned_instance.reload

        # Verify the detached_clone key was removed
        expect(cloned_instance.additional_data).not_to have_key('detached_clone')

        # Verify other keys are preserved
        expect(cloned_instance.additional_data).to eq({ 'cross_pod' => false, 'source_region' => 'us' })
      end
    end

    context 'when detached_clone_request is nil' do
      before do
        cloned_instance.additional_data = { 'source_region' => 'ap' }
        cloned_instance.save!
      end

      it 'should NOT execute the if block: preserve all additional_data unchanged' do
        # Store original additional_data for comparison
        original_additional_data = cloned_instance.additional_data.dup

        expect(cloned_instance).not_to receive(:save!) # Ensure save is not called
        # Execute the worker
        worker.perform(args)

        # Reload to get the current data from database
        cloned_instance.reload

        # Verify that additional_data remains completely unchanged
        # since the if block should not execute when detached_clone_request is nil
        expect(cloned_instance.additional_data).to eq(original_additional_data)
        expect(cloned_instance.additional_data).not_to have_key('detached_clone')
        expect(cloned_instance.additional_data['source_region']).to eq('ap')
      end
    end
  end
end
