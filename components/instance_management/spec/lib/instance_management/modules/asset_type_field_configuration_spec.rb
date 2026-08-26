# frozen_string_literal: true
require_relative '../../../spec_helper'

RSpec.describe InstanceManagement::Modules::AssetTypeFieldConfiguration, instance_management: true do
  include Cmdb::CmdbTestHelper

  it_should_behave_like :ConfigurationActions, {
    module_name: 'AssetTypeFieldConfiguration',
    _partial_status: false,
    _dependencies: false,
    global: true
  }

  before do
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
    allow(InstanceManagement::InstanceModulesConfiguration).to receive(:fetch_configuration).with(:instance_configurations, :CONFIGURATIONS).and_return(InstanceManagement::Constants.const_get(:CONFIGURATIONS))
  end

  it 'does not update name when importing an existing asset type field' do
    ci_type = create_ci_type(parent_ci_type: nil, ancestry: nil, ancestry_depth: 0)
    ci_type_field = create_ci_type_field(ci_type_id: ci_type.id)
    name_before_edit = ci_type_field.name
    ci_type_fields = Asset::CustomFields.new(@account, ci_type, action: 'edit')
    ci_type_fields.edit_field(id: ci_type_field.id, name: Faker::Lorem.characters(number: 10))
    ci_type_field.reload
    expect(ci_type_field.name).to eq(name_before_edit)
    new_label = Faker::Lorem.characters(number: 10)
    ci_type_fields = Asset::CustomFields.new(@account, ci_type, action: 'edit')
    ci_type_fields.safe_send(:instance_variable_set, '@custom_field_permit_keys', nil)
    ci_type_fields.edit_field(id: ci_type_field.id, label: new_label)
    ci_type_field.reload
    expect(ci_type_field.label).to eq(new_label)
  end

  it 'imports default asset type field' do
    ci_type = create_ci_type(parent_ci_type: nil, ancestry: nil, ancestry_depth: 0)
    ci_type_field = create_ci_type_field(ci_type_id: ci_type.id, name: 'ci_type')
    name = ci_type_field.name
    module_handler = described_class.new
    model_hash = module_handler.export(ci_type_field)
    stub_const('Cmdb::CmdbConstants::CI_DEFAULT_FIELDS', { name.to_s => 'value' })
    status, = module_handler.import(ci_type_field, ci_type_field.api_name, model_hash)
    expect(status.to_i).to eq(InstanceManagement::ConfigSetItem.statuses[:completed])
  end

  it 'merges choices for asset type fields' do
    current_workspace = Workspace.current
    Account.current.global_workspace_from_cache.make_current
    ci_type = create_ci_type(parent_ci_type: nil, ancestry: nil, ancestry_depth: 0)
    ci_type_field = create_nested_custom_field(ci_type_id: ci_type.id)
    module_handler = described_class.new
    model_hash = module_handler.export(ci_type_field)
    status, = module_handler.import(ci_type_field, ci_type_field.api_name, model_hash)
    expect(status.to_i).to eq(InstanceManagement::ConfigSetItem.statuses[:completed])
  ensure
    current_workspace.make_current
  end

  it 'validates choices for asset type fields if duplicates are present' do
    module_handler = described_class.new
    module_handler.send(:validate_choices, {})
    expect do
      module_handler.send(:validate_choices, {
        'Cat First' => {
          'SubCat First' => ['Item First', 'Item first'],
          'SubCat first' => []
        },
        'Cat first' => {}
      })
    end.to raise_error
  end

  it 'imports asset state custom choice' do
    prev_account = Account.current
    @source_account.make_current
    @account = Account.current
    @source_account.workspaces.find_by(template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE).make_current
    source_hardware_type = Cmdb::CiType.hardware
    source_asset_state = Account.current.ci_type_fields.where(ci_type_id: source_hardware_type.id).find_by(field_type: 'default_asset_state')
    choice1 = Cmdb::CiTypeFieldValues.find_or_create_by(name: Faker::Lorem.characters(number: 10), ci_type_field_id: source_asset_state.id)
    choice2 = Cmdb::CiTypeFieldValues.find_or_create_by(name: Faker::Lorem.characters(number: 10), ci_type_field_id: source_asset_state.id)
    model_hash = described_class.new.export(source_asset_state.reload)
    @target_account.make_current
    @target_account.workspaces.find_by(template_type: Workspace::WORKSPACE_GLOBAL_TEMPLATE).make_current
    @account = Account.current
    target_hardware_type = Cmdb::CiType.hardware
    ActsAsTenant.current_tenant = Account.current
    target_asset_state = Account.current.ci_type_fields.where(ci_type_id: target_hardware_type.id).find_by(field_type: 'default_asset_state')
    described_class.new.import(target_asset_state, source_asset_state.api_name, model_hash)
    expect(target_asset_state.choices.include?([choice1.name, choice1.state_id])).to be(true)
    expect(target_asset_state.choices.include?([choice2.name, choice2.state_id])).to be(true)
  ensure
    @account = prev_account.make_current
    ActsAsTenant.current_tenant = nil
  end

  it 'tests verify_all_configurations method' do
    described_class.new.safe_send(:verify_all_configurations)
  end

  describe '#find_child_config_by_api_name' do
    let(:api_name) { 'test_api' }
    let(:account) { Account.current }
    let(:child_module_type) { 'User' }
    let(:workspace) { Workspace.current }
    let(:config) { described_class.new }
    let!(:ci_type_field_value) do
      FactoryBot.build(:ci_type_field_value, account_id: account.id, api_name: api_name, state_id: 99)
    end

    it 'returns state_id if a matching record is found' do
      allow(Cmdb::CiTypeFieldValues).to receive(:find_by).with(account_id: account.id, api_name: api_name)
        .and_return(ci_type_field_value)
      expect(config.find_child_config_by_api_name(child_module_type, api_name, workspace)).to eq(99)
    end

    it 'returns nil if no matching record is found' do
      Cmdb::CiTypeFieldValues.where(account_id: account.id, api_name: api_name).delete_all
      expect(config.find_child_config_by_api_name(child_module_type, api_name, workspace)).to be_nil
    end

    it 'works even if workspace is nil' do
      allow(Cmdb::CiTypeFieldValues).to receive(:find_by).with(account_id: account.id, api_name: api_name)
        .and_return(ci_type_field_value)
      expect(config.find_child_config_by_api_name(child_module_type, api_name, nil)).to eq(99)
    end
  end

  describe '#sync_configuration_cache' do
    let(:config) { described_class.new }
    let(:entity_api_name) { 'api_name' }
    let(:model_id) { 123 }
    let!(:ci_type) { FactoryBot.create(:ci_type) }
    let!(:ci_type_field) do
      FactoryBot.build(:ci_type_field, name: 'sample', ci_type_id: ci_type.id, field_type: field_type)
    end
    let(:field_type) { 'custom_text' }

    it 'calls only super if model is not a default asset state' do
      expect_any_instance_of(Workspace)
        .to receive(:cache_configuration).with(:AssetTypeFieldConfiguration, entity_api_name, model_id)
      expect_any_instance_of(Workspace).not_to receive(:bulk_cache_configurations)
      config.sync_configuration_cache(entity_api_name, model_id, ci_type_field)
    end

    context 'when model is a default asset state' do
      let(:field_type) { 'default_asset_state' }

      it 'calls super and sync_asset_states_in_cache' do
        expect_any_instance_of(Workspace)
          .to receive(:cache_configuration).with(:AssetTypeFieldConfiguration, entity_api_name, model_id)
        expect_any_instance_of(Workspace).to receive(:bulk_cache_configurations)
        config.sync_configuration_cache(entity_api_name, model_id, ci_type_field)
      end

      it 'handles model.ci_type_field_values with nils gracefully' do
        ci_type_field.ci_type_field_values.destroy_all
        expect_any_instance_of(Workspace)
          .to receive(:cache_configuration).with(:AssetTypeFieldConfiguration, entity_api_name, model_id)
        expect_any_instance_of(Workspace).to receive(:bulk_cache_configurations)
        expect { config.sync_configuration_cache(entity_api_name, model_id, ci_type_field) }.not_to raise_error
      end
    end
  end

  describe '#validate_ancestor' do
    let(:config) { described_class.new }
    let!(:ci_type) { FactoryBot.build(:ci_type) }

    it 'raises ImportValidationException when ancestry does not match' do
      mismatched_ancestors = ['not_matching_api_name']
      expect do
        config.send(:validate_ancestor, ci_type, mismatched_ancestors)
      end.to raise_error(
        InstanceManagement::Exceptions::ImportValidationException,
        I18n.t('instance_management.config_validations.asset_type.ancestry_mismatch')
      )
    end
  end

  describe '#transform_aws_region_field' do
    let(:config) { described_class.new }
    let!(:ci_type) { FactoryBot.create(:ci_type) }
    let!(:ci_type_field) { FactoryBot.build(:ci_type_field, ci_type_id: ci_type.id) }

    it 'sets field_options to {"static_choices"=>true} if field_type is default_aws_region and field_options is blank' do
      model_hash = { field_type: 'default_aws_region', field_options: nil }
      config.send(:transform_aws_region_field, ci_type_field, model_hash)
      expect(model_hash[:field_options]).to eq({ 'static_choices' => true })
    end

    it 'does not overwrite field_options if already present' do
      model_hash = { field_type: 'default_aws_region', field_options: { 'foo' => 'bar' } }
      config.send(:transform_aws_region_field, ci_type_field, model_hash)
      expect(model_hash[:field_options]).to eq({ 'foo' => 'bar' })
    end

    it 'does nothing if field_type is not default_aws_region' do
      model_hash = { field_type: 'custom_text', field_options: nil }
      config.send(:transform_aws_region_field, ci_type_field, model_hash)
      expect(model_hash[:field_options]).to be_nil
    end
  end

  describe '#handle_picklist_configuration' do
    let(:config) { described_class.new }

    it 'calls the given method on each record and recurses into sub_picklist_values' do
      parent = FactoryBot.build(:picklist_value)
      child = FactoryBot.build(:picklist_value)
      allow(parent).to receive(:sub_picklist_values).and_return([child])
      allow(child).to receive(:sub_picklist_values).and_return([])
      expect(parent).to receive(:touch)
      expect(child).to receive(:touch)
      config.send(:handle_picklist_configuration, [parent], :touch)
    end
  end

  describe '#construct_hyperlink' do
    let(:config) { described_class.new }
    let!(:ci_type_field) { FactoryBot.build(:ci_type_field, ci_type_id: 11) }

    it 'returns the correct edit URL for the model' do
      expect(config.send(:construct_hyperlink, ci_type_field)).to eq('/cmdb/ci_type_fields/11/edit')
    end
  end

  describe '#fallback_url' do
    let(:config) { described_class.new }

    it 'returns /cmdb/ci_types regardless of input' do
      expect(config.send(:fallback_url, 123)).to eq('/cmdb/ci_types')
      expect(config.send(:fallback_url, nil)).to eq('/cmdb/ci_types')
    end
  end

  private

  def successful_import_model
    new_model_data_from_source
  end

  def expected_keys
    %i[name label description active field_type required field_options is_unique deleted col_type ci_type_api_name type choices levels table_name column_name ci_type_ancestors nested_choices_hash]
  end

  def update_attribute_value
    [:label, Faker::Lorem.word]
  end

  def new_model_data_from_source
    allow_any_instance_of(InstanceManagement::Modules::AssetTypeFieldConfiguration)
      .to(receive(:resolve).with(:AssetTypeConfiguration, 'hardware')) do
      Account.current.ci_types.find_by(api_name: 'hardware').id
    end
    create_ci_type_field(ci_type_id: Account.current.ci_types.hardware.id)
  end

  def new_model_data_with_dependency
    new_model_data_from_source
  end

  def model_dependency_list
    %w[Cmdb::CiType]
  end

  def model_for_api_name(label = nil)
    ci_type_name = 'IM testing CiTypeField'
    ci_type = Account.current.ci_types.find_by(label: ci_type_name) ||
      create_ci_type(label: ci_type_name, account_id: Account.current.id)
    previous_account = Account.current
    @target_account.make_current
    Account.current.ci_types.find_by(label: ci_type_name) ||
      create_ci_type(label: ci_type_name, account_id: @target_account.id)
    previous_account.make_current
    create_ci_type_field(ci_type_id: ci_type.id, label: label)
  end

  def update_api_name_attribute(model)
    model.update(label: Faker::Name.name)
  end

  def api_name_attribute
    :label
  end

  def model_scoper
    Account.current.ci_type_fields
  end

  def expect_api_name_result(target_model_hash, export_hash)
    target_model_hash.delete(:name)
    export_hash.delete(:name)
    expect(JsonCompare.get_diff(target_model_hash, export_hash)).to eq({})
  end

  it 'populates instance configuration' do
    ci_type_id = Account.current.ci_types.first.id
    ci_nested_field = create_nested_custom_field(ci_type_id: ci_type_id)
    expect(ci_nested_field.im_required).to be(true)
    ci_type_field = create_ci_type_field
    expect(ci_type_field.im_required).to be(false)
  end

  def max_name_length
    58
  end
end
