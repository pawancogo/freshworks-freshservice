# frozen_string_literal: true
require 'spec_helper'

RSpec.describe InstanceManagement::UpdateClonedInstances, type: :worker, instance_management: true do
  let(:account) do
    Account.current || @account
  end

  before do
    account.make_current
    allow_any_instance_of(InstanceManagement::ClonedInstance).to receive(:validate_source_instance_status).and_return(true)
  end

  context 'when action is soft_delete' do
    it 'soft deletes active sandboxes and sets deleted_via when provided' do
      InstanceManagement::ClonedInstance.find_by(cloned_account_id: account.id) ||
        InstanceManagement::ClonedInstance.create_default_instance

      cloned_account_id = Faker::Number.number(digits: 4).to_i
      cloned_instance = FactoryBot.create(:cloned_instance,
                                          parent_account_id: account.id,
                                          source_account_id: account.id,
                                          cloned_account_id: cloned_account_id,
                                          status: InstanceManagement::ClonedInstance.statuses[:completed])

      described_class.new.perform({ account_id: account.id, action: 'soft_delete', deleted_via: 'suspension' })

      cloned_instance.reload
      expect(cloned_instance.status).to eq('soft_deleted')
      expect(cloned_instance.deleted_via).to eq('suspension')
    end

    it 'handles soft_delete without deleted_via' do
      InstanceManagement::ClonedInstance.find_by(cloned_account_id: account.id) ||
        InstanceManagement::ClonedInstance.create_default_instance

      cloned_account_id = Faker::Number.number(digits: 4).to_i
      cloned_instance = FactoryBot.create(:cloned_instance,
                                          parent_account_id: account.id,
                                          source_account_id: account.id,
                                          cloned_account_id: cloned_account_id,
                                          status: InstanceManagement::ClonedInstance.statuses[:completed])

      described_class.new.perform({ account_id: account.id, action: 'soft_delete' })

      cloned_instance.reload
      expect(cloned_instance.status).to eq('soft_deleted')
      expect(cloned_instance.deleted_via).to be_nil
    end
  end

  context 'when action is restore_deleted' do
    it 'invokes RestoreSandboxWorker for the most recent system soft-deleted sandbox' do
      cloned_account_id = Faker::Number.number(digits: 4).to_i
      sandbox = FactoryBot.create(:cloned_instance,
                                  parent_account_id: account.id,
                                  source_account_id: account.id,
                                  cloned_account_id: cloned_account_id,
                                  status: InstanceManagement::ClonedInstance.statuses[:soft_deleted],
                                  additional_data: { 'deleted_via' => 'suspension', 'original_domain' => 'acme', 'new_domain' => 'tmp' })
      sandbox.reload # Ensure the JSON is properly saved

      worker = InstanceManagement::RestoreSandboxWorker.new
      allow(InstanceManagement::RestoreSandboxWorker).to receive(:new).and_return(worker)
      allow(worker).to receive(:perform).and_return(true)

      described_class.new.perform({ account_id: account.id, action: 'restore_deleted' })

      expect(worker).to have_received(:perform).with(sandbox.cloned_account_id, sandbox.source_account_id)
    end

    it 'does not invoke RestoreSandboxWorker when no system soft-deleted sandbox exists' do
      FactoryBot.create(:cloned_instance,
                        parent_account_id: account.id,
                        source_account_id: account.id,
                        cloned_account_id: Faker::Number.number(digits: 4),
                        status: InstanceManagement::ClonedInstance.statuses[:soft_deleted],
                        additional_data: {})

      worker = InstanceManagement::RestoreSandboxWorker.new
      allow(InstanceManagement::RestoreSandboxWorker).to receive(:new).and_return(worker)
      allow(worker).to receive(:perform)

      described_class.new.perform({ account_id: account.id, action: 'restore_deleted' })

      expect(worker).not_to have_received(:perform)
    end
  end

  context 'error handling' do
    it 'handles unknown action gracefully' do
      expect { described_class.new.perform({ account_id: account.id, action: 'unknown_action' }) }.not_to raise_error
    end

    it 'handles perform errors and re-raises them' do
      worker = described_class.new
      allow(worker).to receive(:handle_soft_delete).and_raise(StandardError.new('Test error'))
      expect(Rails.logger).to receive(:error).with(/UpdateClonedInstances perform failed/)

      expect { worker.perform({ account_id: account.id, action: 'soft_delete' }) }.to raise_error(StandardError, 'Test error')
    end
  end

  describe '#find_recent_system_deleted_sandbox' do
    it 'finds the most recent system soft-deleted sandbox' do
      cloned_account_id1 = Faker::Number.number(digits: 4).to_i
      cloned_account_id2 = Faker::Number.number(digits: 4).to_i

      _sandbox1 = FactoryBot.create(:cloned_instance,
                                  parent_account_id: account.id,
                                  source_account_id: account.id,
                                  cloned_account_id: cloned_account_id1,
                                  status: InstanceManagement::ClonedInstance.statuses[:soft_deleted],
                                  additional_data: { 'deleted_via' => 'suspension' },
                                  created_at: 2.days.ago)

      sandbox2 = FactoryBot.create(:cloned_instance,
                                  parent_account_id: account.id,
                                  source_account_id: account.id,
                                  cloned_account_id: cloned_account_id2,
                                  status: InstanceManagement::ClonedInstance.statuses[:soft_deleted],
                                  additional_data: { 'deleted_via' => 'downgrade' },
                                  created_at: 1.day.ago)

      result = described_class.new.send(:find_recent_system_deleted_sandbox)
      expect(result.id).to eq(sandbox2.id)
    end

    it 'returns nil when no system soft-deleted sandbox exists' do
      cloned_account_id = Faker::Number.number(digits: 4).to_i
      FactoryBot.create(:cloned_instance,
                        parent_account_id: account.id,
                        source_account_id: account.id,
                        cloned_account_id: cloned_account_id,
                        status: InstanceManagement::ClonedInstance.statuses[:soft_deleted],
                        additional_data: {})

      result = described_class.new.send(:find_recent_system_deleted_sandbox)
      expect(result).to be_nil
    end
  end

  describe '#restore_sandbox' do
    it 'handles missing original_domain gracefully' do
      cloned_account_id = Faker::Number.number(digits: 4).to_i
      sandbox = FactoryBot.create(:cloned_instance,
                                  parent_account_id: account.id,
                                  source_account_id: account.id,
                                  cloned_account_id: cloned_account_id,
                                  status: InstanceManagement::ClonedInstance.statuses[:soft_deleted],
                                  additional_data: { 'deleted_via' => 'suspension' })

      expect(Rails.logger).to receive(:error).with(/Cannot restore sandbox.*original_domain missing/)

      described_class.new.send(:restore_sandbox, sandbox)
    end

    it 'marks sandbox with restore_failed when restore fails' do
      cloned_account_id = Faker::Number.number(digits: 4).to_i
      sandbox = FactoryBot.create(:cloned_instance,
                                  parent_account_id: account.id,
                                  source_account_id: account.id,
                                  cloned_account_id: cloned_account_id,
                                  status: InstanceManagement::ClonedInstance.statuses[:soft_deleted],
                                  additional_data: { 'deleted_via' => 'suspension', 'original_domain' => 'acme' })

      worker = InstanceManagement::RestoreSandboxWorker.new
      allow(InstanceManagement::RestoreSandboxWorker).to receive(:new).and_return(worker)
      allow(worker).to receive(:perform).and_raise(StandardError.new('Restore failed'))

      expect(Rails.logger).to receive(:error).with(/Failed to restore sandbox/)
      expect { described_class.new.send(:restore_sandbox, sandbox) }.to raise_error(StandardError)

      expect(sandbox.reload.deleted_via).to eq('restore_failed')
    end
  end

  describe '#handle_soft_delete' do
    it 'handles errors when soft deleting individual sandboxes' do
      InstanceManagement::ClonedInstance.find_by(cloned_account_id: account.id) ||
        InstanceManagement::ClonedInstance.create_default_instance

      cloned_account_id = Faker::Number.number(digits: 4).to_i
      cloned_instance = FactoryBot.create(:cloned_instance,
                                          parent_account_id: account.id,
                                          source_account_id: account.id,
                                          cloned_account_id: cloned_account_id,
                                          status: InstanceManagement::ClonedInstance.statuses[:completed])

      allow(cloned_instance).to receive(:soft_delete).and_raise(StandardError.new('Delete failed'))
      allow(Account.current).to receive(:cloned_instances).and_return(double(other_active_instances: [cloned_instance]))

      expect(Rails.logger).to receive(:error).with(/Failed to soft delete sandbox/)

      described_class.new.send(:handle_soft_delete, { account_id: account.id, deleted_via: 'suspension' })
    end

    it 'returns early when no active sandboxes exist' do
      InstanceManagement::ClonedInstance.find_by(cloned_account_id: account.id) ||
        InstanceManagement::ClonedInstance.create_default_instance

      allow(Account.current).to receive(:cloned_instances).and_return(double(other_active_instances: []))

      expect(Account.current.cloned_instances.other_active_instances).not_to receive(:each)

      described_class.new.send(:handle_soft_delete, { account_id: account.id })
    end
  end
end
