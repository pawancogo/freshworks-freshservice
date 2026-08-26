# frozen_string_literal: true
require 'rails_helper'

RSpec.describe InstanceManagement::ClonedInstance, type: :model, instance_management: true do
  before do
    allow_any_instance_of(InstanceManagement::ClonedInstance).to receive(:validate_source_account?).and_return(false)
    allow(MigrationService::Steps::OrganizeWs::ApiNamePopulator).to receive(:instance_creation_blocked?).and_return(false)
  end

  describe 'validations' do
    let(:user) { Account.current.users.last }
    subject { Account.current.current_instance || FactoryBot.create(:cloned_instance, {created_by: user.id, updated_by: user.id, cloned_account_id: Faker::Number.number(digits: 4)}) }

    it { is_expected.to validate_presence_of(:name) }
    it { is_expected.to validate_uniqueness_of(:name).scoped_to([:parent_account_id]).case_insensitive }
  end

  describe 'associations' do
    it { is_expected.to belong_to(:cloned_account).class_name('Account').inverse_of(false) }
    it { is_expected.to belong_to(:create_user).class_name('User').optional(true) }
    it { is_expected.to belong_to(:update_user).class_name('User').optional(true) }
  end

  describe 'enums' do
    it { is_expected.to define_enum_for(:status).with_values(in_progress: 0, created: 1, completed: 2, trashed: 3, creation_error: 4, sync_error: 5, destroy_error: 6, soft_deleted: 7, account_created: 8, meta_in_progress: 9, configuration_in_progress: 10, detached: 11) }
    it { is_expected.to define_enum_for(:clone_type).with_values(uat: 1, test_instance: 2) }
  end

  describe 'callbacks' do
    it 'sets deleted_via when soft_delete is called with a reason' do
      RSpec::Mocks.with_temporary_scope do
        allow_any_instance_of(Workspace).to receive(:primary_email_config).and_return(EmailConfig.first)
        @cloned_account = Account.find_by(name: 'Cloned account') || create_new_esm_account(+'Cloned account', +'clone-test')
      end
      cloned_instance = FactoryBot.create(:cloned_instance, { cloned_account_id: @cloned_account.id })
      allow(cloned_instance).to receive(:production?).and_return(false)
      allow(cloned_instance).to receive(:change_cloned_domain)

      cloned_instance.soft_delete(deleted_via: 'suspension')

      expect(cloned_instance.status).to eq('soft_deleted')
      expect(cloned_instance.deleted_via).to eq('suspension')
      expect(cloned_instance.system_deleted?).to be(true)
    end

    it 'does not set deleted_via for user initiated soft_delete' do
      RSpec::Mocks.with_temporary_scope do
        allow_any_instance_of(Workspace).to receive(:primary_email_config).and_return(EmailConfig.first)
        @cloned_account = Account.find_by(name: 'Cloned account') || create_new_esm_account(+'Cloned account', +'clone-test')
      end
      cloned_instance = FactoryBot.create(:cloned_instance, { cloned_account_id: @cloned_account.id })
      allow(cloned_instance).to receive(:production?).and_return(false)
      allow(cloned_instance).to receive(:change_cloned_domain)

      cloned_instance.soft_delete

      expect(cloned_instance.status).to eq('soft_deleted')
      expect(cloned_instance.deleted_via).to be_nil
      expect(cloned_instance.system_deleted?).to be(false)
    end

    it 'should abort production destroy' do
      default_instance = InstanceManagement::ClonedInstance.find_by(cloned_account_id: Account.current.id)
      default_instance ||= InstanceManagement::ClonedInstance.create_default_instance
      allow_any_instance_of(InstanceManagement::ClonedInstance).to receive(:production?).and_return(true)
      expect { default_instance.soft_delete }.to throw_symbol(:abort)
    end

    it 'should abort production destroy even with deleted_via option' do
      default_instance = InstanceManagement::ClonedInstance.find_by(cloned_account_id: Account.current.id)
      default_instance ||= InstanceManagement::ClonedInstance.create_default_instance
      allow_any_instance_of(InstanceManagement::ClonedInstance).to receive(:production?).and_return(true)
      expect { default_instance.soft_delete(deleted_via: 'suspension') }.to throw_symbol(:abort)
    end
  end

  describe '#soft_delete' do
    let(:cloned_instance) { FactoryBot.create(:cloned_instance, cloned_account_id: Faker::Number.number(digits: 4).to_i, source_account_id: Account.current.id, parent_account_id: Account.current.id) }
    let(:domain_mapping) { double(domain: 'test.example.com') }

    before do
      RSpec::Mocks.with_temporary_scope do
        allow_any_instance_of(Workspace).to receive(:primary_email_config).and_return(EmailConfig.first)
        @cloned_account = Account.find_by(name: 'Cloned account') || create_new_esm_account(+'Cloned account', +'clone-test')
      end
      allow(cloned_instance).to receive(:production?).and_return(false)
      allow(DomainMapping).to receive(:find_by).and_return(domain_mapping)
      allow(SecureRandom).to receive(:hex).and_return('randomhex123')
      allow(MigrationService::Steps::OrganizeWs::ApiNamePopulator).to receive(:try_enqueue_api_name_populator)
      allow(cloned_instance).to receive(:handle_post_deletion)
      allow(cloned_instance).to receive(:change_cloned_domain)
    end

    it 'applies soft delete metadata with deleted_via' do
      cloned_instance.soft_delete(deleted_via: 'suspension')

      expect(cloned_instance.status).to eq('soft_deleted')
      expect(cloned_instance.deleted_via).to eq('suspension')
      expect(cloned_instance.system_deleted?).to be(true)
    end

    it 'applies soft delete metadata without deleted_via' do
      cloned_instance.soft_delete

      expect(cloned_instance.status).to eq('soft_deleted')
      expect(cloned_instance.name).to include(' (Deleted)')
      expect(cloned_instance.deleted_via).to be_nil
    end

    it 'calls handle_post_deletion before applying metadata' do
      expect(cloned_instance).to receive(:handle_post_deletion).ordered
      expect(cloned_instance).to receive(:apply_soft_delete_metadata).with({}).ordered

      cloned_instance.soft_delete
    end

    it 'calls handle_post_deletion before applying metadata with options' do
      expect(cloned_instance).to receive(:handle_post_deletion).ordered
      expect(cloned_instance).to receive(:apply_soft_delete_metadata).with(hash_including(deleted_via: 'suspension')).ordered

      cloned_instance.soft_delete(deleted_via: 'suspension')
    end

    it 'enqueues api name populator after save' do
      expect(MigrationService::Steps::OrganizeWs::ApiNamePopulator).to receive(:try_enqueue_api_name_populator).with(Account.current, 'InstanceDestroy')

      cloned_instance.soft_delete
    end

    it 'throws :abort for production instances' do
      allow(cloned_instance).to receive(:production?).and_return(true)

      expect { cloned_instance.soft_delete }.to throw_symbol(:abort)
    end

    it 'throws :abort for production instances even with options' do
      allow(cloned_instance).to receive(:production?).and_return(true)

      expect { cloned_instance.soft_delete(deleted_via: 'suspension') }.to throw_symbol(:abort)
    end

    it 'returns save result' do
      allow(cloned_instance).to receive(:save).and_return(true)
      expect(cloned_instance.soft_delete).to be(true)
    end

    it 'returns false when save fails' do
      allow(cloned_instance).to receive(:save).and_return(false)
      expect(cloned_instance.soft_delete).to be(false)
    end

    it 'handles different deletion reasons' do
      allow_any_instance_of(InstanceManagement::ClonedInstance).to receive(:cloned_limit)
      reasons = %w[suspension downgrade feature_removed]
      index = 0
      while index < reasons.length
        reason = reasons[index]
        unique_cloned_account_id = Faker::Number.number(digits: 6).to_i + index
        test_instance = FactoryBot.create(:cloned_instance, cloned_account_id: unique_cloned_account_id, source_account_id: Account.current.id, parent_account_id: Account.current.id)
        allow(test_instance).to receive(:production?).and_return(false)
        allow(DomainMapping).to receive(:find_by).and_return(domain_mapping)
        allow(SecureRandom).to receive(:hex).and_return('randomhex123')
        allow(MigrationService::Steps::OrganizeWs::ApiNamePopulator).to receive(:try_enqueue_api_name_populator)
        allow(test_instance).to receive(:handle_post_deletion)
        allow(test_instance).to receive(:change_cloned_domain)

        test_instance.soft_delete(deleted_via: reason)

        expect(test_instance.deleted_via).to eq(reason)
        test_instance.destroy
        index += 1
      end
    end

    it 'preserves existing additional_data when setting deleted_via' do
      cloned_instance.additional_data = { 'existing_key' => 'value' }
      cloned_instance.soft_delete(deleted_via: 'suspension')

      expect(cloned_instance.additional_data['existing_key']).to eq('value')
      expect(cloned_instance.additional_data['deleted_via']).to eq('suspension')
    end
  end

  describe '#apply_soft_delete_metadata' do
    let(:cloned_instance) { FactoryBot.create(:cloned_instance, cloned_account_id: Faker::Number.number(digits: 4).to_i, source_account_id: Account.current.id, parent_account_id: Account.current.id, name: 'Test Instance') }
    let(:domain_mapping) { double(domain: 'test.example.com') }

    before do
      allow(DomainMapping).to receive(:find_by).with(account_id: cloned_instance.cloned_account_id).and_return(domain_mapping)
      allow(SecureRandom).to receive(:hex).and_return('randomhex123')
    end

    it 'sets name with (Deleted) suffix' do
      cloned_instance.send(:apply_soft_delete_metadata, {})

      expect(cloned_instance.name).to eq('Test Instance (Deleted)')
    end

    it 'sets status to soft_deleted' do
      cloned_instance.send(:apply_soft_delete_metadata, {})

      expect(cloned_instance.status).to eq('soft_deleted')
    end

    it 'sets original_domain from cloned_account_data' do
      cloned_instance.send(:apply_soft_delete_metadata, {})

      expect(cloned_instance.additional_data[:original_domain]).to eq('test.example.com')
    end

    it 'sets new_domain using SecureRandom.hex' do
      cloned_instance.send(:apply_soft_delete_metadata, {})

      expect(cloned_instance.additional_data[:new_domain]).to eq('randomhex123')
    end

    it 'sets deleted_via when provided in options' do
      cloned_instance.send(:apply_soft_delete_metadata, deleted_via: 'downgrade')

      expect(cloned_instance.additional_data['deleted_via']).to eq('downgrade')
    end

    it 'does not set deleted_via when not provided' do
      cloned_instance.send(:apply_soft_delete_metadata, {})

      expect(cloned_instance.additional_data['deleted_via']).to be_nil
    end

    it 'initializes additional_data if nil' do
      cloned_instance.additional_data = nil
      cloned_instance.send(:apply_soft_delete_metadata, {})

      expect(cloned_instance.additional_data).to be_a(Hash)
      expect(cloned_instance.additional_data[:original_domain]).to eq('test.example.com')
    end

    it 'does not set deleted_via when empty string' do
      cloned_instance.send(:apply_soft_delete_metadata, deleted_via: '')

      expect(cloned_instance.additional_data['deleted_via']).to be_nil
    end

    it 'does not set deleted_via when nil' do
      cloned_instance.send(:apply_soft_delete_metadata, deleted_via: nil)

      expect(cloned_instance.additional_data['deleted_via']).to be_nil
    end

    it 'handles missing domain gracefully' do
      allow(DomainMapping).to receive(:find_by).and_return(nil)
      cloned_instance.send(:apply_soft_delete_metadata, {})

      expect(cloned_instance.additional_data[:original_domain]).to be_nil
      expect(cloned_instance.additional_data[:new_domain]).to eq('randomhex123')
    end

    it 'preserves existing additional_data keys when setting deleted_via' do
      cloned_instance.additional_data = { 'existing_key' => 'existing_value' }
      cloned_instance.send(:apply_soft_delete_metadata, deleted_via: 'suspension')

      expect(cloned_instance.additional_data['existing_key']).to eq('existing_value')
      expect(cloned_instance.additional_data['deleted_via']).to eq('suspension')
    end
  end

  describe '#system_deleted?' do
    let(:cloned_instance) { FactoryBot.create(:cloned_instance, cloned_account_id: Faker::Number.number(digits: 4).to_i, source_account_id: Account.current.id, parent_account_id: Account.current.id) }

    it 'returns true when deleted_via is present' do
      cloned_instance.additional_data = { 'deleted_via' => 'suspension' }
      cloned_instance.save!

      expect(cloned_instance.system_deleted?).to be(true)
    end

    it 'returns false when deleted_via is not present' do
      cloned_instance.additional_data = {}
      cloned_instance.save!

      expect(cloned_instance.system_deleted?).to be(false)
    end

    it 'returns false when additional_data is nil' do
      cloned_instance.additional_data = nil
      cloned_instance.save!

      expect(cloned_instance.system_deleted?).to be(false)
    end
  end

  describe '#mark_deleted_via!' do
    let(:cloned_instance) { FactoryBot.create(:cloned_instance, cloned_account_id: Faker::Number.number(digits: 4).to_i, source_account_id: Account.current.id, parent_account_id: Account.current.id) }

    it 'sets deleted_via in additional_data and saves' do
      cloned_instance.mark_deleted_via!('downgrade')

      expect(cloned_instance.deleted_via).to eq('downgrade')
      expect(cloned_instance.system_deleted?).to be(true)
    end

    it 'initializes additional_data if nil' do
      cloned_instance.additional_data = nil
      cloned_instance.mark_deleted_via!('feature_removed')

      expect(cloned_instance.deleted_via).to eq('feature_removed')
    end

    it 'overwrites existing deleted_via' do
      cloned_instance.additional_data = { 'deleted_via' => 'suspension' }
      cloned_instance.save!

      cloned_instance.mark_deleted_via!('downgrade')

      expect(cloned_instance.deleted_via).to eq('downgrade')
    end
  end

  describe '#clear_deleted_via!' do
    let(:cloned_instance) { FactoryBot.create(:cloned_instance, cloned_account_id: Faker::Number.number(digits: 4).to_i, source_account_id: Account.current.id, parent_account_id: Account.current.id) }

    it 'removes deleted_via from additional_data and saves' do
      cloned_instance.additional_data = { 'deleted_via' => 'suspension' }
      cloned_instance.save!

      cloned_instance.clear_deleted_via!

      expect(cloned_instance.deleted_via).to be_nil
      expect(cloned_instance.system_deleted?).to be(false)
    end

    it 'preserves other additional_data keys' do
      cloned_instance.additional_data = { 'deleted_via' => 'suspension', 'other_key' => 'value' }
      cloned_instance.save!

      cloned_instance.clear_deleted_via!

      expect(cloned_instance.additional_data['other_key']).to eq('value')
      expect(cloned_instance.deleted_via).to be_nil
    end

    it 'returns early when deleted_via is not present' do
      cloned_instance.additional_data = { 'other_key' => 'value' }
      cloned_instance.save!

      expect(cloned_instance).not_to receive(:save!)

      cloned_instance.clear_deleted_via!
    end

    it 'returns early when additional_data is nil' do
      cloned_instance.additional_data = nil
      cloned_instance.save!

      expect(cloned_instance).not_to receive(:save!)

      cloned_instance.clear_deleted_via!
    end
  end

  describe '#deleted_via' do
    let(:cloned_instance) { FactoryBot.create(:cloned_instance, cloned_account_id: Faker::Number.number(digits: 4).to_i, source_account_id: Account.current.id, parent_account_id: Account.current.id) }

    it 'returns the deleted_via value when present' do
      cloned_instance.additional_data = { 'deleted_via' => 'suspension' }
      cloned_instance.save!

      expect(cloned_instance.deleted_via).to eq('suspension')
    end

    it 'returns nil when deleted_via is not present' do
      cloned_instance.additional_data = {}
      cloned_instance.save!

      expect(cloned_instance.deleted_via).to be_nil
    end

    it 'returns nil when additional_data is nil' do
      cloned_instance.additional_data = nil
      cloned_instance.save!

      expect(cloned_instance.deleted_via).to be_nil
    end

    it 'handles different deletion reasons' do
      %w[suspension downgrade feature_removed].each do |reason|
        cloned_instance.additional_data = { 'deleted_via' => reason }
        cloned_instance.save!

        expect(cloned_instance.deleted_via).to eq(reason)
      end
    end
  end

  describe '.create_default_instance' do
    it 'creates a new ClonedInstance with default attributes' do
      default_instance = InstanceManagement::ClonedInstance.find_by(cloned_account_id: Account.current.id)
      default_instance ||= InstanceManagement::ClonedInstance.create_default_instance
      expect(default_instance.name).to eq("#{Account.current.name} (#{I18n.t('instance_management.cloned_instance.production')})")
      expect(default_instance.description).to eq(I18n.t('instance_management.cloned_instance.production_description'))
      expect(default_instance.clone_type).to eq('test_instance')
      expect(default_instance.status).to eq('account_created')
      expect(default_instance.source_account_id).to eq(Account.current.id)
      expect(default_instance.parent_account_id).to eq(Account.current.id)
      expect(default_instance.cloned_account_id).to eq(Account.current.id)
    end
  end

  describe 'Detached Clone Methods' do
    describe 'Detached clone' do
      let(:test_user) { Account.current.users.first }

      before do
        # Ensure source account has a valid current_instance for validation
        source_instance = InstanceManagement::ClonedInstance.find_by(cloned_account_id: Account.current.id) ||
                          InstanceManagement::ClonedInstance.create_default_instance
        allow(Account.current).to receive(:current_instance).and_return(source_instance)
        allow(User).to receive(:current).and_return(test_user)
        allow(Account).to receive(:current).and_return(Account.current)
        # Prevent validation from running by stubbing the condition
        allow_any_instance_of(InstanceManagement::ClonedInstance).to receive(:validate_source_account?).and_return(false)
      end

      let(:cloned_instance) do
        Account.current.current_instance || FactoryBot.create(:cloned_instance,
                                                              cloned_account_id: Faker::Number.number(digits: 4).to_i,
                                                              source_account_id: Account.current.id,
                                                              parent_account_id: Account.current.id)
      end

      describe '#post_cloned_instance_jobs - detached clone early return' do
        before do
          allow(cloned_instance).to receive(:meta_in_progress!)
          allow(SidekiqWorker).to receive(:enqueue)
          allow(GlobalSidekiqWorker).to receive(:enqueue)
          allow(cloned_instance).to receive(:populate_configuration_for_source_account)
        end

        context 'when detached_clone? returns true' do
          before do
            allow(cloned_instance).to receive(:detached_clone?).and_return(true)
          end

          it 'should return early without enqueuing dependency calculator worker' do
            expect(SidekiqWorker).not_to receive(:enqueue).with(InstanceManagement::DependencyCalculatorWorker, anything)

            cloned_instance.send(:post_cloned_instance_jobs)
          end

          it 'should return early without enqueuing co records clone worker' do
            expect(GlobalSidekiqWorker).not_to receive(:enqueue).with(InstanceManagement::CoRecordsCloneWorker, anything)

            cloned_instance.send(:post_cloned_instance_jobs)
          end

          it 'should still call meta_in_progress! before early return' do
            expect(cloned_instance).to receive(:meta_in_progress!)

            cloned_instance.send(:post_cloned_instance_jobs)
          end

          it 'should call populate_configuration_for_source_account before early return' do
            expect(cloned_instance).to receive(:populate_configuration_for_source_account).with(nil)

            cloned_instance.send(:post_cloned_instance_jobs)
          end
        end

        context 'when detached_clone? returns false' do
          before do
            allow(cloned_instance).to receive(:detached_clone?).and_return(false)
            allow(cloned_instance).to receive(:cloned_account_id).and_return(12345)
            allow(cloned_instance).to receive(:source_account_id).and_return(Account.current.id)
          end

          it 'should enqueue dependency calculator worker' do
            expected_params = {
              account_id: 12345,
              acts_as_tenant: true,
              operation_context: InstanceManagement::ConfigSet.operation_contexts[:clone_account],
              action: :populate
            }
            expect(SidekiqWorker).to receive(:enqueue).with(InstanceManagement::DependencyCalculatorWorker, hash_including(expected_params))

            cloned_instance.send(:post_cloned_instance_jobs)
          end

          it 'should enqueue co records clone worker' do
            expected_params = {
              account_id: Account.current.id,
              acts_as_tenant: true,
              source_account_id: Account.current.id,
              target_account_id: 12345
            }
            expect(GlobalSidekiqWorker).to receive(:enqueue).with(InstanceManagement::CoRecordsCloneWorker, hash_including(expected_params))

            cloned_instance.send(:post_cloned_instance_jobs)
          end

          it 'should call meta_in_progress! and continue processing' do
            expect(cloned_instance).to receive(:meta_in_progress!)
            expect(SidekiqWorker).to receive(:enqueue)
            expect(GlobalSidekiqWorker).to receive(:enqueue)

            cloned_instance.send(:post_cloned_instance_jobs)
          end
        end
      end
    end
  end
end
