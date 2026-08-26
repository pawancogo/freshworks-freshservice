# frozen_string_literal: true
require_relative '../../../spec_helper'

RSpec.describe InstanceManagement::Modules::AssetConfiguration, instance_management: true do
  include Cmdb::CmdbTestHelper
  include Cmdb::ProductHelper
  include DepartmentsTestHelper
  include GroupHelper

  before_all do
    @account = Account.current
    Workspace.primary_workspace.make_current
  end

  it_should_behave_like :ConfigurationActions, { module_name: 'AssetConfiguration', _partial_status: false, _dependencies: false, global: false }

  before do
    allow_any_instance_of(::InstanceManagement::ConfigurationConcern).to receive(:configuration_allowed?).and_return(true)
  end

  context 'IM api Name' do
    it 'should be testing generate api name with nil' do
      asset = Cmdb::ConfigItem.new
      asset.generate_api_name(nil)
      expect(asset.api_name.present?).to eq(false)
    end

    it 'should be testing generate api name with some char' do
      asset = Cmdb::ConfigItem.new
      asset.generate_api_name('base_name')
      expect(asset.api_name.present?).to eq(true)
    end
  end

  describe '#find_config_by_api_name' do
    let(:api_name) { 'sample' }
    let(:asset_config) { described_class.new }
    let(:workspace_config_item) { FactoryBot.build(:cmdb_config_item, api_name: api_name, workspace_id: Workspace.current.display_id) }
    let(:account_config_item) { FactoryBot.build(:cmdb_config_item, api_name: api_name, account_id: Account.current.id) }

    it 'returns config item from workspace if found' do
      allow(Workspace.current).to receive_message_chain(:config_items, :find_by)
        .with(api_name: api_name).and_return(workspace_config_item)
      expect(asset_config.find_config_by_api_name(api_name)).to eq(workspace_config_item)
    end

    it 'returns config item from account if not found in workspace' do
      allow(Workspace.current).to receive_message_chain(:config_items, :find_by)
        .with(api_name: api_name).and_return(nil)
      allow(Account.current).to receive_message_chain(:config_items, :find_by)
        .with(api_name: api_name).and_return(account_config_item)
      expect(asset_config.find_config_by_api_name(api_name)).to eq(account_config_item)
    end

    it 'returns nil if not found in workspace or account' do
      allow(Workspace.current).to receive_message_chain(:config_items, :find_by)
        .with(api_name: api_name).and_return(nil)
      allow(Account.current).to receive_message_chain(:config_items, :find_by)
        .with(api_name: api_name).and_return(nil)
      expect(asset_config.find_config_by_api_name(api_name)).to be_nil
    end

    it 'uses provided workspace if given' do
      other_workspace = FactoryBot.build(:workspace)
      allow(Workspace).to receive(:current).and_return(other_workspace)
      allow(other_workspace).to receive_message_chain(:config_items, :find_by)
        .with(api_name: api_name).and_return(workspace_config_item)
      expect(asset_config.find_config_by_api_name(api_name, other_workspace)).to eq(workspace_config_item)
    end

    # Additional edge case: both workspace and account return the same object
    it 'returns the workspace config item even if account has the same api_name' do
      allow(Workspace.current).to receive_message_chain(:config_items, :find_by)
        .with(api_name: api_name).and_return(workspace_config_item)
      allow(Account.current).to receive_message_chain(:config_items, :find_by)
        .with(api_name: api_name).and_return(account_config_item)
      expect(asset_config.find_config_by_api_name(api_name)).to eq(workspace_config_item)
    end
  end

  describe '#validate_ancestor' do
    let(:asset_config) { described_class.new }
    let(:asset_type) { FactoryBot.build(:ci_type) }
    let(:source_ancestors) { %w[parent1 parent2] }

    it 'does nothing if asset_type is nil' do
      expect { asset_config.send(:validate_ancestor, nil, source_ancestors) }.not_to raise_error
    end

    it 'does nothing if asset_type.ancestors is blank' do
      allow(asset_type).to receive(:ancestors).and_return([])
      expect { asset_config.send(:validate_ancestor, asset_type, source_ancestors) }.not_to raise_error
    end

    it 'does nothing if asset_type.ancestors.map(&:api_name) matches source_ancestors' do
      ancestor1 = FactoryBot.build(:ci_type, api_name: 'parent1')
      ancestor2 = FactoryBot.build(:ci_type, api_name: 'parent2')
      allow(asset_type).to receive(:ancestors).and_return([ancestor1, ancestor2])
      expect { asset_config.send(:validate_ancestor, asset_type, %w[parent1 parent2]) }.not_to raise_error
    end

    it 'raises ImportValidationException if ancestors do not match' do
      ancestor1 = FactoryBot.build(:ci_type, api_name: 'parent1')
      ancestor2 = FactoryBot.build(:ci_type, api_name: 'parentX')
      allow(asset_type).to receive(:ancestors).and_return([ancestor1, ancestor2])
      expect do
        asset_config.send(:validate_ancestor, asset_type, %w[parent1 parent2])
      end.to raise_error(InstanceManagement::Exceptions::ImportValidationException)
    end
  end

  let(:configuration) { described_class.new }

  describe '#resolve_custom_field_value_reference' do
    let(:field) { double('Field', field_type: field_type, name: 'test_field') }
    let(:field_value_api_name) { 'test_api_name' }

    context 'when field type is default_vendor' do
      let(:field_type) { 'default_vendor' }

      it 'resolves vendor configuration' do
        expect(configuration).to receive(:resolve)
          .with(:VendorConfiguration, field_value_api_name)

        configuration.send(:resolve_custom_field_value_reference, field, field_value_api_name)
      end
    end

    context 'when field type is default_product' do
      let(:field_type) { 'default_product' }

      it 'resolves product configuration' do
        expect(configuration).to receive(:resolve)
          .with(:ProductConfiguration, field_value_api_name)

        configuration.send(:resolve_custom_field_value_reference, field, field_value_api_name)
      end
    end

    context 'when field type is default_asset_state' do
      let(:field_type) { 'default_asset_state' }

      it 'resolves asset state configuration' do
        expect(configuration).to receive(:resolve)
          .with(:AssetStateConfiguration, field_value_api_name)

        configuration.send(:resolve_custom_field_value_reference, field, field_value_api_name)
      end
    end

    context 'when field type is default_domain' do
      let(:field_type) { 'default_domain' }
      let(:domain) { instance_double('Domain', id: 123) }
      let(:domains_relation) { class_double('Domain') }

      before do
        allow(Account.current).to receive(:domains).and_return(domains_relation)
        allow(domains_relation).to receive(:find_or_create_by)
          .with(name: field_value_api_name)
          .and_return(domain)
      end

      it 'finds or creates domain and returns its id' do
        result = configuration.send(:resolve_custom_field_value_reference, field, field_value_api_name)
        expect(result).to eq(123)
      end
    end

    context 'when field type is default_installed_machine' do
      let(:field_type) { 'default_installed_machine' }

      it 'resolves asset configuration with partial completion' do
        expect(configuration).to receive(:resolve)
          .with(:AssetConfiguration, field_value_api_name, save_partially_completed: true)

        configuration.send(:resolve_custom_field_value_reference, field, field_value_api_name)
      end
    end

    context 'when field type is unknown' do
      let(:field_type) { 'unknown_type' }

      it 'raises an error with appropriate message' do
        expect do
          configuration.send(:resolve_custom_field_value_reference, field, field_value_api_name)
        end.to raise_error(StandardError, "Unable to resolve value for #{field_type}")
      end
    end
  end

  describe '#construct_hyperlink' do
    let(:model) { FactoryBot.build(:cmdb_config_item, display_id: 123) }

    it 'constructs the correct hyperlink for the asset' do
      expected_url = '/cmdb/items/123'
      expect(configuration.send(:construct_hyperlink, model)).to eq(expected_url)
    end

    it 'uses the display_id from the model' do
      model = FactoryBot.build(:cmdb_config_item, display_id: 456)
      expected_url = '/cmdb/items/456'
      expect(configuration.send(:construct_hyperlink, model)).to eq(expected_url)
    end
  end

  describe '#fallback_url' do
    it 'returns the default CMDB items URL' do
      expect(configuration.send(:fallback_url, nil)).to eq('/cmdb/items')
    end

    it 'ignores the workspace_id parameter' do
      expect(configuration.send(:fallback_url, 123)).to eq('/cmdb/items')
    end

    it 'returns a string with the correct format' do
      result = configuration.send(:fallback_url, 999)
      expect(result).to be_a(String)
      expect(result).to eq('/cmdb/items')
    end
  end

  private

  def successful_import_model
    new_model_data_from_source
  end

  def expected_keys
    %i[name asset_tag impact description end_of_life assigned_on usage_type salvage ci_type_api_name location_api_name department_api_name user_api_name group_api_name agent_api_name depreciation_api_name custom_fields ci_type_ancestors]
  end

  def update_attribute_value
    [:name, Faker::Lorem.word]
  end

  def new_model_data_from_source
    allow_any_instance_of(Cmdb::ConfigItem).to(receive(:enable_ci?).and_return(true))
    allow_any_instance_of(InstanceManagement::Modules::AssetConfiguration).to receive(:resolve).and_call_original
    allow_any_instance_of(InstanceManagement::Modules::AssetConfiguration).to(receive(:resolve).with(:AssetTypeConfiguration, 'hardware')) do
      Account.current.ci_types.find_by(api_name: 'hardware').id
    end
    create_config_item({ ci_type_id: Account.current.ci_types.hardware.id, requester_id: User.last.id, workspace_id: Workspace.current.display_id })
  end

  def new_model_data_with_dependency
    location = create_location
    dep1 = create_department(account_id: Account.current.id)
    depreciation = create_finance_depreciation
    group = create_group(Account.current)
    allow_any_instance_of(Cmdb::ConfigItem).to(receive(:enable_ci?).and_return(true))
    allow_any_instance_of(InstanceManagement::Modules::AssetConfiguration).to receive(:resolve).and_call_original
    allow_any_instance_of(InstanceManagement::Modules::AssetConfiguration).to(receive(:resolve).with(:AssetTypeConfiguration, 'hardware')) do
      Account.current.ci_types.find_by(api_name: 'hardware').id
    end
    create_config_item({account_id: Account.current.id, ci_type_id: Account.current.ci_types.hardware.id, requester_id: User.last.id, workspace_id: Workspace.current.display_id, location_id: location.id, department_id: dep1.id, group_id: group.id, author_id: User.last.id, depreciation_id: depreciation.id })
  end

  # def model_dependency_list
  #   %w(Cmdb::CiType Cmdb::Location Group Itil::Department Cmdb::Finance::Depreciation Itil::Product)
  # end

  def model_for_api_name(name = nil)
    allow_any_instance_of(Cmdb::ConfigItem).to(receive(:enable_ci?).and_return(true))
    ci_type_name = 'IM testing Asset'
    requester_email = 'im_testing@freshservice.com'
    requester = add_new_user(Account.current, {email: requester_email })
    parent_ci_type = Account.current.ci_types.find_by(label: ci_type_name) || create_ci_type(label: ci_type_name, account_id: Account.current.id)
    previous_account = Account.current
    @target_account.make_current
    add_new_user(@target_account, {email: requester_email })
    Account.current.ci_types.find_by(label: ci_type_name) || create_ci_type(label: ci_type_name, account_id: @target_account.id)
    previous_account.make_current
    create_im_config_item({ ci_type_id: parent_ci_type.id, requester_id: requester.id, workspace_id: Workspace.current.display_id, name: name, display_id: rand(1..1000) })
  end

  def model_scoper
    Account.current.config_items.where(workspace_id: Workspace.current.display_id)
  end

  def create_im_config_item(params)
    asset = build_config_item(params, nil)
    asset.safe_send(:set_api_name)
    asset.save(validate: false)
    asset
  end

  def api_name_value(model)
    "#{model.api_name_generator.call(model)}__#{model.display_id}"
  end

  def delete_error(model_updated, api_name)
    expect(model_updated.api_name.split('__').first).to eq(api_name.split('__').first)
  end

  def model_with_same_name(source_name)
    expect(model_for_api_name(source_name)).not_to be_nil
  end

  def max_name_length
    173
  end
end
