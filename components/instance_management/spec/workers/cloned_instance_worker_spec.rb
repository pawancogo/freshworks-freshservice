# frozen_string_literal: true
require 'spec_helper'

RSpec.describe InstanceManagement::ClonedInstanceWorker, type: :worker, instance_management: true do
  it 'should not allow instance creation when api name population is not completed' do
    RSpec::Mocks.with_temporary_scope do
      account = Account.current
      cloned_instance = InstanceManagement::ClonedInstance.find_by(source_account_id: Account.current.id, cloned_account_id: Account.current.id)
      cloned_instance ||= FactoryBot.create(:cloned_instance, { name: 'Prod', status: 'completed', source_account_id: Account.current.id, cloned_account_id: Account.current.id })
      allow_any_instance_of(described_class).to receive(:perform_data_copy).and_return(true)
      allow(MigrationService::Steps::OrganizeWs::ApiNamePopulator).to receive(:instance_creation_blocked?).and_return(true)
      described_class.new.perform({account_id: account.id, current_user_email: User.first.email, instance_mapping_id: cloned_instance.id, acts_as_tenant: true })
    end
  end

  it 'should allow instance creation' do
    RSpec::Mocks.with_temporary_scope do
      account = Account.current
      cloned_instance = InstanceManagement::ClonedInstance.find_by(source_account_id: Account.current.id, cloned_account_id: Account.current.id)
      cloned_instance ||= FactoryBot.create(:cloned_instance, { name: 'Prod', status: 'completed', source_account_id: Account.current.id, cloned_account_id: Account.current.id })
      allow(MigrationService::Steps::OrganizeWs::ApiNamePopulator).to receive(:instance_creation_blocked?).and_return(false)
      allow_any_instance_of(described_class).to receive(:delete_existing_instance).and_return(true)
      allow_any_instance_of(described_class).to receive(:create_instance).and_return(true)
      allow_any_instance_of(described_class).to receive(:perform_data_copy).and_return(true)
      result = described_class.new.perform({account_id: account.id, current_user_email: User.first.email, instance_mapping_id: cloned_instance.id, acts_as_tenant: true })
      expect(result).to eq(true)
    end
  end

  describe 'cross_pod conditional instance creation' do
    let(:worker) { described_class.new }
    let(:account) { Account.current }
    let(:user) { User.first }
    let(:cloned_instance) { Account.current.current_instance || FactoryBot.create(:cloned_instance, name: 'Test Instance', status: 'in_progress', source_account_id: account.id, cloned_account_id: account.id) }
    let(:args) { { account_id: account.id, current_user_email: user.email, instance_mapping_id: cloned_instance.id, acts_as_tenant: true } }

    before do
      allow(MigrationService::Steps::OrganizeWs::ApiNamePopulator).to receive(:instance_creation_blocked?).and_return(false)
      allow(worker).to receive(:delete_existing_instance).and_return(true)
      allow(worker).to receive(:perform_data_copy).and_return(true)
      allow(worker).to receive(:create_instance).and_return(true)
      allow(Sharding).to receive(:select_shard_of).and_yield
    end

    context 'when cross_pod is true in additional_data' do
      before do
        cloned_instance.additional_data = { 'cross_pod' => true }
        cloned_instance.save!
      end

      it 'should NOT call create_instance (cross_pod flow skips instance creation)' do
        expect(worker).not_to receive(:create_instance)
        worker.perform(args)
      end

      it 'should still call perform_data_copy' do
        expect(worker).to receive(:perform_data_copy).with(args.deep_symbolize_keys)
        worker.perform(args)
      end
    end

    context 'when cross_pod is false in additional_data' do
      before do
        cloned_instance.additional_data = { 'cross_pod' => false }
        cloned_instance.save!
      end

      it 'should call create_instance (cross_pod is false)' do
        expect(worker).to receive(:create_instance)
        worker.perform(args)
      end
    end

    context 'when cross_pod key is missing from additional_data' do
      before do
        cloned_instance.additional_data = { 'detached_clone' => true, 'source_region' => 'us' }
        cloned_instance.save!
      end

      it 'should call create_instance (cross_pod key missing)' do
        expect(worker).to receive(:create_instance)
        worker.perform(args)
      end
    end

    context 'when additional_data is nil' do
      before do
        cloned_instance.additional_data = nil
        cloned_instance.save!
      end

      it 'should call create_instance (additional_data is nil)' do
        expect(worker).to receive(:create_instance)
        worker.perform(args)
      end
    end

    context 'when additional_data is empty hash' do
      before do
        cloned_instance.additional_data = {}
        cloned_instance.save!
      end

      it 'should call create_instance (cross_pod key missing in empty hash)' do
        expect(worker).to receive(:create_instance)
        worker.perform(args)
      end
    end

    context 'when cross_pod is truthy string value' do
      before do
        cloned_instance.additional_data = { 'cross_pod' => 'enabled' }
        cloned_instance.save!
      end

      it 'should NOT call create_instance (truthy string evaluates to true)' do
        expect(worker).not_to receive(:create_instance)
        worker.perform(args)
      end
    end

    context 'when cross_pod is string "false"' do
      before do
        cloned_instance.additional_data = { 'cross_pod' => 'false' }
        cloned_instance.save!
      end

      it 'should NOT call create_instance (string "false" is truthy in Ruby)' do
        expect(worker).not_to receive(:create_instance)
        worker.perform(args)
      end
    end

    context 'when cross_pod is integer 0' do
      before do
        cloned_instance.additional_data = { 'cross_pod' => 0 }
        cloned_instance.save!
      end

      it 'should NOT call create_instance (integer 0 is truthy in Ruby)' do
        expect(worker).not_to receive(:create_instance)
        worker.perform(args)
      end
    end

    context 'when cross_pod is nil explicitly' do
      before do
        cloned_instance.additional_data = { 'cross_pod' => nil }
        cloned_instance.save!
      end

      it 'should call create_instance (explicit nil is falsy)' do
        expect(worker).to receive(:create_instance)
        worker.perform(args)
      end
    end

    context 'nested hash scenarios' do
      context 'when cross_pod is at root level of additional_data' do
        before do
          cloned_instance.additional_data = {
            'cross_pod' => true,
            'metadata' => {
              'source_region' => 'us',
              'target_region' => 'eu'
            }
          }
          cloned_instance.save!
        end

        it 'should NOT call create_instance (dig finds cross_pod at root level)' do
          expect(worker).not_to receive(:create_instance)
          worker.perform(args)
        end
      end

      context 'when cross_pod is nested deeper than root level' do
        before do
          cloned_instance.additional_data = {
            'metadata' => {
              'cross_pod' => true,
              'source_region' => 'us'
            }
          }
          cloned_instance.save!
        end

        it 'should call create_instance (dig only looks at root level)' do
          expect(worker).to receive(:create_instance)
          worker.perform(args)
        end
      end
    end
  end
end
