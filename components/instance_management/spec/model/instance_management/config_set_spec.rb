# frozen_string_literal: true
require 'rails_helper'

RSpec.describe InstanceManagement::ConfigSet, type: :model, instance_management: true do
  let(:current_instance) {  Account.current.current_instance || FactoryBot.create(:cloned_instance, { name: 'Prod', status: 'completed' }) }
  let(:current_workspace) {  Account.current.workspaces.create({name: Faker::Name.name, state: 1, template_type: Workspace::TEMPLATE_TYPE[:hr], primary: false}) }

  before do
    allow_any_instance_of(InstanceManagement::ConfigSet).to receive(:target_cloned_instance).and_return(current_instance)
    allow(Workspace).to receive(:current).and_return(current_workspace)
  end

  describe 'associations' do
    it { should belong_to(:account) }
    it { should belong_to(:target_account).class_name('Account').inverse_of(:config_sets) }
    it { should belong_to(:source_cloned_instance).class_name('InstanceManagement::ClonedInstance').inverse_of(:config_sets) }
  end

  describe 'enums' do
    it { should define_enum_for(:status).with_values(not_initiated: 0, initiated: 1, in_progress: 2, completed: 3, failed: 4, partially_failed: 5, permission_failed: 6, trashed: 7, import_initiated: 9) }
    it { should define_enum_for(:operation_type).with_values(export_set: 1, import_set: 2, configuration_set: 3) }
  end

  describe 'validations' do
    it { should validate_presence_of(:name) }
  end

  describe 'callbacks' do
    describe '#set_default_values' do
      let(:config_set) { FactoryBot.create(:config_set, { workspace_id: Faker::Number.number(digits: 2), target_instance_id: current_instance.id }) }
      let(:user) { Account.current.users.last }

      it 'sets default values for operation_type and status' do
        user.make_current
        allow_any_instance_of(User).to receive(:current).and_return(user)
        config_set.set_default_values

        expect(config_set.operation_type).to eq('export_set')
        expect(config_set.status).to eq('not_initiated')
        expect(config_set.created_by).to eq(user.id)
        expect(config_set.updated_by).to eq(user.id)
      end
    end
  end

  it 'should delete non initiated config sets by workspace_id' do
    FactoryBot.create(:config_set,
      {
        workspace_id: Workspace.primary_workspace_display_id,
        target_instance_id: Faker::Number.number(digits: 5).to_i,
        status: InstanceManagement::ConfigSet.statuses[:not_initiated],
        operation_type: InstanceManagement::ConfigSet.operation_types[:export_set],
        operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync]
      }
    )

    expect_any_instance_of(InstanceManagement::ConfigSet).to receive(:all_config_set_items).at_least(:once).and_call_original
    InstanceManagement::ConfigSet.empty_config_sets_by_ws(Workspace.primary_workspace_display_id)
  end

  it 'should move config sets from global workspace by workspace_id' do
    conf_set_name = Faker::Lorem.characters(number: 20)
    target_instance_id = Faker::Number.number(digits: 5).to_i
    FactoryBot.create(:config_set,
      {
        name: conf_set_name,
        account_id: @account.id,
        target_instance_id: target_instance_id,
        workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
        operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync]
      }
    )
    FactoryBot.create(:config_set,
      {
        name: conf_set_name,
        account_id: @account.id,
        target_instance_id: target_instance_id,
        workspace_id: Workspace.primary_workspace_display_id,
        operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync]
      }
    )
    test_sets = @account.config_sets.where(name: conf_set_name, target_instance_id: target_instance_id).load
    allow_any_instance_of(Account).to receive(:config_sets).and_return(test_sets)

    expect_any_instance_of(InstanceManagement::ConfigSet).to receive(:update).
      with({workspace_id: Workspace.primary_workspace_display_id}).at_least(:once).and_call_original
    expect_any_instance_of(InstanceManagement::ConfigSet).to receive(:update).
      with({workspace_id: Workspace.primary_workspace_display_id, name: "#{conf_set_name} (Moved From Global Settings)"}).at_least(:once).and_call_original
    InstanceManagement::ConfigSet.move_config_sets_from_gs_to_ws(Workspace.primary_workspace_display_id)
  end

  describe '#trigger_clone_if_required' do
    let(:config_set) { described_class.new(id: 1, source_account_id: 2, account_id: 3) }

    before do
      allow(MicroserviceFlowService).to receive(:all_services_met_status?).and_return(true)
      allow(config_set).to receive(:microservice_status_update).and_return(described_class::STATUS[:CONFIGURATION_SYNCED])
      allow(GlobalSidekiqWorker).to receive(:enqueue)
      allow(SidekiqWorker).to receive(:enqueue)
      allow(config_set).to receive(:configuration_set?).and_return(true)
      allow(MicroserviceFlowService).to receive(:trigger_import)
    end

    it 'enqueues ExportDataWorker if status is CONFIGURATION_SYNCED' do
      expect(GlobalSidekiqWorker).to receive(:enqueue).with(InstanceManagement::ExportDataWorker, hash_including(account_id: 2, config_set_id: 1, acts_as_tenant: true))
      config_set.trigger_clone_if_required
    end

    it 'enqueues DependencyCalculatorWorker if status is DATA_EXPORT_PROCESSED and configuration_set? is true' do
      allow(config_set).to receive(:microservice_status_update).and_return(described_class::STATUS[:DATA_EXPORT_PROCESSED])
      allow(config_set).to receive(:configuration_set?).and_return(true)
      expect(SidekiqWorker).to receive(:enqueue).with(InstanceManagement::DependencyCalculatorWorker, hash_including(account_id: 3, acts_as_tenant: true, action: :populate))
      config_set.trigger_clone_if_required
    end

    it 'triggers import if status is DATA_EXPORT_PROCESSED and configuration_set? is false' do
      allow(config_set).to receive(:microservice_status_update).and_return(described_class::STATUS[:DATA_EXPORT_PROCESSED])
      allow(config_set).to receive(:configuration_set?).and_return(false)
      expect(config_set).to receive(:microservice_status_update=).with(nil)
      expect(MicroserviceFlowService).to receive(:trigger_import).with(config_set)
      config_set.trigger_clone_if_required
    end

    it 'does nothing if all_services_met_status? is false' do
      allow(MicroserviceFlowService).to receive(:all_services_met_status?).and_return(false)
      expect(GlobalSidekiqWorker).not_to receive(:enqueue)
      expect(SidekiqWorker).not_to receive(:enqueue)
      expect(MicroserviceFlowService).not_to receive(:trigger_import)
      config_set.trigger_clone_if_required
    end
  end

  describe '#initialize_defaults' do
    let(:config_set) { described_class.new }
    let(:workspace) { double('Workspace', display_id: 42) }

    before do
      allow(Workspace).to receive(:current).and_return(workspace)
    end

    it 'calls initialize_export_set if export_set? is true' do
      allow(config_set).to receive(:export_set?).and_return(true)
      allow(config_set).to receive(:import_set?).and_return(false)
      expect(config_set).to receive(:initialize_export_set)
      config_set.send(:initialize_defaults)
    end

    it 'calls initialize_import_set if import_set? is true' do
      allow(config_set).to receive(:export_set?).and_return(false)
      allow(config_set).to receive(:import_set?).and_return(true)
      expect(config_set).to receive(:initialize_import_set)
      config_set.send(:initialize_defaults)
    end

    it 'sets workspace_id to Workspace.current.display_id if workspace_id is nil' do
      allow(config_set).to receive(:export_set?).and_return(false)
      allow(config_set).to receive(:import_set?).and_return(false)
      config_set.workspace_id = nil
      config_set.send(:initialize_defaults)
      expect(config_set.workspace_id).to eq(42)
    end

    it 'does not overwrite workspace_id if already set' do
      allow(config_set).to receive(:export_set?).and_return(false)
      allow(config_set).to receive(:import_set?).and_return(false)
      config_set.workspace_id = 99
      config_set.send(:initialize_defaults)
      expect(config_set.workspace_id).to eq(99)
    end
  end

  describe '#validate_cloned_instance - direct cross_pod testing' do
    let(:user) { FactoryBot.create(:user) }
    let(:source_instance) { FactoryBot.build(:cloned_instance, created_by: user.id, updated_by: user.id) }
    let(:target_instance) { FactoryBot.build(:cloned_instance, created_by: user.id, updated_by: user.id) }
    let(:config_set) { FactoryBot.build(:config_set) }

    before do
      user.make_current
      allow(config_set).to receive(:target_cloned_instance).and_return(target_instance)
      allow(config_set).to receive(:source_cloned_instance).and_return(source_instance)
      allow(config_set).to receive(:new_record?).and_return(true)
      allow(config_set).to receive(:configuration_set?).and_return(false)
    end

    context 'export_set operation (non-UI) - cross_pod validation' do
      before do
        allow(config_set).to receive(:export_set?).and_return(true)
        allow(config_set).to receive(:from_ui).and_return(false)
        # Make target instance invalid to test cross_pod override
        allow(target_instance).to receive(:present?).and_return(true)
        allow(target_instance).to receive(:created?).and_return(false)
        allow(target_instance).to receive(:completed_or_account_created?).and_return(false)
      end

      context 'when cross_pod is true' do
        before do
          target_instance.additional_data = { 'cross_pod' => true }
        end

        it 'should not add validation error' do
          config_set.send(:validate_cloned_instance)
          expect(config_set.errors[:target_instance_id]).to be_empty
        end
      end

      context 'when cross_pod is false' do
        before do
          target_instance.additional_data = { 'cross_pod' => false }
        end

        it 'should add validation error' do
          config_set.send(:validate_cloned_instance)
          expect(config_set.errors[:target_instance_id]).to include(I18n.t('activerecord.errors.models.instance_management/config_set.invalid_target_account'))
        end
      end

      context 'when cross_pod is nil (key missing)' do
        before do
          target_instance.additional_data = { 'detached_clone' => true }
        end

        it 'should add validation error' do
          config_set.send(:validate_cloned_instance)
          expect(config_set.errors[:target_instance_id]).to include(I18n.t('activerecord.errors.models.instance_management/config_set.invalid_target_account'))
        end
      end

      context 'when additional_data is nil' do
        before do
          target_instance.additional_data = nil
        end

        it 'should add validation error' do
          config_set.send(:validate_cloned_instance)
          expect(config_set.errors[:target_instance_id]).to include(I18n.t('activerecord.errors.models.instance_management/config_set.invalid_target_account'))
        end
      end

      context 'when cross_pod is truthy but not boolean true' do
        before do
          target_instance.additional_data = { 'cross_pod' => 'enabled' }
        end

        it 'should not add validation error (truthy value passes)' do
          config_set.send(:validate_cloned_instance)
          expect(config_set.errors[:target_instance_id]).to be_empty
        end
      end

      context 'when cross_pod is falsy and target instance is valid' do
        before do
          target_instance.additional_data = { 'cross_pod' => false }
          allow(target_instance).to receive(:created?).and_return(true)
        end

        it 'should not add validation error (valid instance state overrides false cross_pod)' do
          config_set.send(:validate_cloned_instance)
          expect(config_set.errors[:target_instance_id]).to be_empty
        end
      end
    end

    context 'import_set operation - cross_pod validation' do
      before do
        allow(config_set).to receive(:export_set?).and_return(false)
        allow(config_set).to receive(:import_set?).and_return(true)
        # Make source instance invalid to test cross_pod override
        allow(source_instance).to receive(:present?).and_return(true)
        allow(source_instance).to receive(:created?).and_return(false)
        allow(source_instance).to receive(:configuration_in_progress?).and_return(false)
        allow(source_instance).to receive(:completed_or_account_created?).and_return(false)
      end

      context 'when cross_pod is true' do
        before do
          target_instance.additional_data = { 'cross_pod' => true }
        end

        it 'should not add validation error' do
          config_set.send(:validate_cloned_instance)
          expect(config_set.errors[:source_instance_id]).to be_empty
        end
      end

      context 'when cross_pod is false' do
        before do
          target_instance.additional_data = { 'cross_pod' => false }
        end

        it 'should add validation error' do
          config_set.send(:validate_cloned_instance)
          expect(config_set.errors[:source_instance_id]).to include(I18n.t('activerecord.errors.models.instance_management/config_set.invalid_source_account'))
        end
      end

      context 'when cross_pod is nil (key missing)' do
        before do
          target_instance.additional_data = { 'detached_clone' => true }
        end

        it 'should add validation error' do
          config_set.send(:validate_cloned_instance)
          expect(config_set.errors[:source_instance_id]).to include(I18n.t('activerecord.errors.models.instance_management/config_set.invalid_source_account'))
        end
      end

      context 'when cross_pod is falsy but source instance is valid' do
        before do
          target_instance.additional_data = { 'cross_pod' => false }
          allow(source_instance).to receive(:created?).and_return(true)
        end

        it 'should not add validation error (valid source instance state overrides false cross_pod)' do
          config_set.send(:validate_cloned_instance)
          expect(config_set.errors[:source_instance_id]).to be_empty
        end
      end
    end

    context 'cross_pod precedence testing' do
      before do
        allow(config_set).to receive(:export_set?).and_return(true)
        allow(config_set).to receive(:from_ui).and_return(false)
      end

      context 'when cross_pod is true and target instance is invalid' do
        before do
          target_instance.additional_data = { 'cross_pod' => true }
          allow(target_instance).to receive(:present?).and_return(true)
          allow(target_instance).to receive(:created?).and_return(false)
          allow(target_instance).to receive(:completed_or_account_created?).and_return(false)
        end

        it 'should pass validation (cross_pod takes precedence)' do
          config_set.send(:validate_cloned_instance)
          expect(config_set.errors[:target_instance_id]).to be_empty
        end
      end

      context 'when cross_pod is false and target instance is valid' do
        before do
          target_instance.additional_data = { 'cross_pod' => false }
          allow(target_instance).to receive(:present?).and_return(true)
          allow(target_instance).to receive(:created?).and_return(true)
          allow(target_instance).to receive(:completed_or_account_created?).and_return(false)
        end

        it 'should pass validation (valid instance state overrides false cross_pod)' do
          config_set.send(:validate_cloned_instance)
          expect(config_set.errors[:target_instance_id]).to be_empty
        end
      end

      context 'when cross_pod is nil and target instance is invalid' do
        before do
          target_instance.additional_data = { 'detached_clone' => true }
          allow(target_instance).to receive(:present?).and_return(true)
          allow(target_instance).to receive(:created?).and_return(false)
          allow(target_instance).to receive(:completed_or_account_created?).and_return(false)
        end

        it 'should fail validation (both conditions fail)' do
          config_set.send(:validate_cloned_instance)
          expect(config_set.errors[:target_instance_id]).to include(I18n.t('activerecord.errors.models.instance_management/config_set.invalid_target_account'))
        end
      end
    end

    context 'safe navigation edge cases' do
      before do
        allow(config_set).to receive(:export_set?).and_return(true)
        allow(config_set).to receive(:from_ui).and_return(false)
      end

      context 'when target_cloned_instance.additional_data is nil' do
        before do
          target_instance.additional_data = nil
          allow(target_instance).to receive(:present?).and_return(true)
          allow(target_instance).to receive(:created?).and_return(false)
          allow(target_instance).to receive(:completed_or_account_created?).and_return(false)
        end

        it 'should handle gracefully and add validation error' do
          expect { config_set.send(:validate_cloned_instance) }.not_to raise_error
          expect(config_set.errors[:target_instance_id]).to include(I18n.t('activerecord.errors.models.instance_management/config_set.invalid_target_account'))
        end
      end
    end

    context 'method bypass conditions' do
      context 'when record is not new' do
        before do
          allow(config_set).to receive(:new_record?).and_return(false)
          target_instance.additional_data = { 'cross_pod' => false }
        end

        it 'should bypass validation entirely' do
          config_set.send(:validate_cloned_instance)
          expect(config_set.errors).to be_empty
        end
      end

      context 'when operation is configuration_set' do
        before do
          allow(config_set).to receive(:configuration_set?).and_return(true)
          target_instance.additional_data = { 'cross_pod' => false }
        end

        it 'should bypass validation entirely' do
          config_set.send(:validate_cloned_instance)
          expect(config_set.errors).to be_empty
        end
      end
    end
  end
end
