# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe InstanceManagement::Modules::ServiceAssetConfiguration, instance_management: true do
  include Cmdb::CmdbTestHelper
  include Cmdb::ProductHelper
  include DepartmentsTestHelper
  include GroupHelper
  EAGER_LOAD_ASSET_ASSOCIATIONS = [:location, :department, :user, :group, :agent, :depreciation, :cmdb_ci_level_0_field, :cmdb_ci_level_1_field, :cmdb_ci_level_2_field, :cmdb_ci_level_3_field, :cmdb_ci_level_4_field, ci_type: [ci_type_fields: [:nested_fields]]].freeze

  before_all do
    @account = Account.current
    Workspace.primary_workspace.make_current
  end

  it_should_behave_like :ConfigurationActions, { module_name: 'ServiceAssetConfiguration', _partial_status: false, _dependencies: false, global: false }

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

  context '#scoper' do
    let(:service_asset_configuration) { described_class.new }

    before do
      allow(Account).to receive(:current).and_return(@account)
      @service_records = Cmdb::ConfigItem.all
      allow(@account).to receive(:copyable_im_service_asset_list).and_return(@service_records)
    end

    it 'returns the scoped list of service assets' do
      service_asset = Cmdb::ConfigItem.first
      allow(@service_records).to receive(:where).with(deleted: 0).and_return(Cmdb::ConfigItem)
      allow(Cmdb::ConfigItem).to receive(:includes).with(EAGER_LOAD_ASSET_ASSOCIATIONS).and_return(service_asset)

      result = service_asset_configuration.scoper
      expect(result).to eq(service_asset)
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
    allow_any_instance_of(InstanceManagement::Modules::ServiceAssetConfiguration).to receive(:resolve).and_call_original
    allow_any_instance_of(InstanceManagement::Modules::ServiceAssetConfiguration).to(receive(:resolve).with(:AssetTypeConfiguration, 'hardware')) do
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
    allow_any_instance_of(InstanceManagement::Modules::ServiceAssetConfiguration).to receive(:resolve).and_call_original
    allow_any_instance_of(InstanceManagement::Modules::ServiceAssetConfiguration).to(receive(:resolve).with(:AssetTypeConfiguration, 'hardware')) do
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
