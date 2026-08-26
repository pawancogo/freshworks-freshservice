# frozen_string_literal: true
require_relative '../../../spec_helper'
require(Rails.root.join('components/cmdb/spec/helpers/cmdb/data_export/export_options_service_helper.rb'))
RSpec.describe Asset::AssetDataExport::AssetExportOptionsService do
  include Cmdb::CmdbTestHelper
  include Cmdb::DataExport::ExportOptionsServiceHelper

  before do
    @hardware_asset_type = Cmdb::CiType.hardware
    @custom_level_field = create_ci_type_field(ci_type_id: @hardware_asset_type.id, field_type: "custom_date", col_type: "date", column_name: "datetime_ci_01", label: "custom_date_field_#{Time.now.to_i}")
  end

  def inventory_current_view_export_params(args)
    {
        data_hash: args[:data_hash],
        export_type: 'ci',
        export_mode: 'current_view',
        format: 'csv',
        ci_type_id: nil,
        subtree: 1,
        asset_inventory_export: true,
        client_ip: "127.0.0.1",
        filter_view_metadata: {view_id:"all_assets", view_name:"All Assets", is_additional_filter_applied: args[:is_additional_filter_applied]}.to_json,
        export_fields: { 'name' => 'Name', 'ci_type_name' => 'Asset Type', 'business_impact' => 'Impact', 'used_by_email' => 'Used By', 'location_name' => 'Location', 'department_name' => 'Department' }
    }
  end

  def inventory_asset_type_export_params(args = {})
    params = {
        data_hash: [],
        export_type: 'ci',
        export_mode: 'asset_type',
        format: 'csv',
        ci_type_id: args[:ci_type_id],
        asset_inventory_export: true,
        client_ip: "127.0.0.1",
        subtree: args[:subtree] || '0',
        filter_view_metadata: {view_id:"all_assets", view_name:"All Assets", is_additional_filter_applied: false}.to_json,
        export_fields: args[:export_fields]
    }
    params
  end

  def cloud_inventory_current_export_params(args = {})
    params = {
        data_hash: args[:data_hash],
        export_type: 'ci',
        export_mode: 'current_view',
        format: 'csv',
        ci_type_id: nil,
        client_ip: "127.0.0.1",
        subtree: args[:subtree] || false,
        filter_view_metadata: {view_id:"all", view_name:"All Cloud Assets", is_additional_filter_applied: false}.to_json,
        export_fields: { 'name' => 'Name', 'ci_type_name' => 'Asset Type', 'business_impact' => 'Impact', 'used_by_email' => 'Used By', 'location_name' => 'Location', 'department_name' => 'Department' }
    }
    params
  end

  def cloud_inventory_asset_type_export_params(args = {})
    {
        data_hash: args[:data_hash],
        export_type: 'ci',
        export_mode: 'asset_type',
        format: 'csv',
        ci_type_id: args[:ci_type_id],
        client_ip: "127.0.0.1",
        subtree: args[:subtree] || false,
        filter_view_metadata: {view_id:"all", view_name:"All Cloud Assets", is_additional_filter_applied: false}.to_json,
        export_fields: { 'name' => 'Name', 'ci_type_name' => 'Asset Type', 'business_impact' => 'Impact', 'used_by_email' => 'Used By', 'location_name' => 'Location', 'department_name' => 'Department' }
    }
  end

  it 'should log error and return empty hash if exception has occurrred' do
    service_params = inventory_current_view_export_params(data_hash: [], is_additional_filter_applied: false)
    allow_any_instance_of(Asset::AssetDataExport::AssetExportOptionsBuilder).to receive(:build_export_options).and_raise(StandardError)
    expect(Rails.logger).to receive(:error).with(/Exception on building options for asset export for account_id/).at_least(:once)

    expect(described_class.build_options(service_params)).to be_eql({})
  end

  context "Asset Inventory Export" do

    it 'current_view_export should return export options on single workspace mode without additional filters applied' do
      allow(Workspace).to receive(:single_workspace_mode).and_return(true)
      service_params = inventory_current_view_export_params(data_hash: [], is_additional_filter_applied: false)
      columns_workspace_hash = columns_workspace_hash(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
      columns_arr = asset_export_columns_builder(service_params[:export_fields].keys, [])
      expected_export_options = asset_export_options(columns_workspace_hash: columns_workspace_hash, columns: columns_arr, filter_view: JSON.parse(service_params[:filter_view_metadata]))

      expect(described_class.build_options(service_params)).to be_eql(expected_export_options)
    end

    it 'current_view_export should return export options on single workspace mode with additional filters applied' do
      allow(Workspace).to receive(:single_workspace_mode).and_return(true)
      service_params = inventory_current_view_export_params(data_hash: [], is_additional_filter_applied: true)
      columns_workspace_hash = columns_workspace_hash(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
      columns_arr = asset_export_columns_builder(service_params[:export_fields].keys, [])
      expected_export_options = asset_export_options(columns_workspace_hash: columns_workspace_hash, columns: columns_arr, filter_view: JSON.parse(service_params[:filter_view_metadata])
       )

      expect(described_class.build_options(service_params)).to be_eql(expected_export_options)
    end

    it 'asset_type_export should return export options containing custom level field when hardware asset type is selected' do
      allow(Workspace).to receive(:single_workspace_mode).and_return(true)
      export_fields = { 'name' => 'Name', 'ci_type_name' => 'Asset Type', 'business_impact' => 'Impact', 'used_by_email' => 'Used By', 'location_name' => 'Location', 'department_name' => 'Department', 'levelfields' => { "#{@custom_level_field.name}" => @custom_level_field.label, "product_#{@hardware_asset_type.id}" => 'Product' } }
      service_params = inventory_asset_type_export_params(ci_type_id: @hardware_asset_type.id, export_fields: export_fields, subtree: '1')
      columns_workspace_hash = columns_workspace_hash(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
      columns_arr = asset_export_columns_builder(export_fields.except('levelfields').keys, [ { is_default: false, label: @custom_level_field.label},  {is_default: true, name: "product_#{@hardware_asset_type.id}" }])
      expected_export_options = asset_export_options(columns_workspace_hash: columns_workspace_hash, columns: columns_arr, asset_type: { id: @hardware_asset_type.id, name: @hardware_asset_type.label, is_child_type_included: true})
      actual_options = described_class.build_options(service_params)
      expect(actual_options).to be_eql(expected_export_options)
    end

    it 'asset_type_export should return export options when all assets is selected' do
      allow(Workspace).to receive(:single_workspace_mode).and_return(true)
      export_fields = { 'name' => 'Name', 'ci_type_name' => 'Asset Type', 'business_impact' => 'Impact', 'used_by_email' => 'Used By', 'location_name' => 'Location', 'department_name' => 'Department' }
      service_params = inventory_asset_type_export_params(ci_type_id: nil, export_fields: export_fields, subtree: '0')
      columns_workspace_hash = columns_workspace_hash(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
      columns_arr = asset_export_columns_builder(export_fields.keys, [])
      expected_export_options = asset_export_options(columns_workspace_hash: columns_workspace_hash, columns: columns_arr, asset_type: { id: nil, name: "all_assets", is_child_type_included: false})

      expect(described_class.build_options(service_params)).to be_eql(expected_export_options)
    end

    it 'current_view_export should return export options on multi workspace mode without additional filters' do
      allow(Workspace).to receive(:single_workspace_mode).and_return(false)
      service_params = inventory_current_view_export_params(data_hash: [], is_additional_filter_applied: false)
      columns_workspace_hash = columns_workspace_hash(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      columns_arr = asset_export_columns_builder(service_params[:export_fields].keys, [])
      expected_export_options = asset_export_options(columns_workspace_hash: columns_workspace_hash, columns: columns_arr, filter_view: JSON.parse(service_params[:filter_view_metadata]))

      expect(described_class.build_options(service_params)).to be_eql(expected_export_options)
    end

    it 'currenct_view_export should return export options on multi workspace mode with additional filters' do
      allow(Workspace).to receive(:single_workspace_mode).and_return(false)
      service_params = inventory_current_view_export_params(data_hash: ActiveSupport::JSON.encode([{"condition": "workspace_id", "operator": "is_in", "value": "#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}"}]), is_additional_filter_applied: true)
      columns_workspace_hash = columns_workspace_hash(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
      columns_arr = asset_export_columns_builder(service_params[:export_fields].keys, [])
      expected_export_options = asset_export_options(columns_workspace_hash: columns_workspace_hash, columns: columns_arr, filter_view: JSON.parse(service_params[:filter_view_metadata]))

      expect(described_class.build_options(service_params)).to be_eql(expected_export_options)
    end

    it 'asset_type_export should return export options on multi workspace mode' do
      allow(Workspace).to receive(:single_workspace_mode).and_return(false)
      export_fields = { 'name' => 'Name', 'ci_type_name' => 'Asset Type', 'business_impact' => 'Impact', 'used_by_email' => 'Used By', 'location_name' => 'Location', 'department_name' => 'Department', 'levelfields' => { "product_#{@hardware_asset_type.id}" => 'Product' } }
      service_params = inventory_asset_type_export_params(ci_type_id: @hardware_asset_type.id, export_fields: export_fields)
      columns_workspace_hash = columns_workspace_hash(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      columns_arr = asset_export_columns_builder(export_fields.except('levelfields').keys, [{ is_default: true, name: "product_#{@hardware_asset_type.id}" }])
      expected_export_options = asset_export_options(columns_workspace_hash: columns_workspace_hash, columns: columns_arr, asset_type: { id: @hardware_asset_type.id, name: @hardware_asset_type.label, is_child_type_included: false})

      expect(described_class.build_options(service_params)).to be_eql(expected_export_options)
    end

    it 'asset_type_export should return export options on multi workspace mode if export fields is nil' do
      allow(Workspace).to receive(:single_workspace_mode).and_return(false)
      service_params = inventory_asset_type_export_params(ci_type_id: @hardware_asset_type.id, export_fields: nil)
      columns_workspace_hash = columns_workspace_hash(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      expected_export_options = asset_export_options(columns_workspace_hash: columns_workspace_hash, columns: [], asset_type: { id: @hardware_asset_type.id, name: @hardware_asset_type.label, is_child_type_included: false})
      expect(described_class.build_options(service_params)).to be_eql(expected_export_options)
    end
  end

  context "Cloud Inventory Export" do

    it 'current_view_export should return export options on multi workspace mode' do
      allow(Workspace).to receive(:single_workspace_mode).and_return(false)
      service_params = cloud_inventory_current_export_params(data_hash: nil)
      columns_workspace_hash = columns_workspace_hash(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      columns_arr = asset_export_columns_builder(service_params[:export_fields].keys, [])
      expected_export_options = asset_export_options(columns_workspace_hash: columns_workspace_hash, columns: columns_arr, filter_view: JSON.parse(service_params[:filter_view_metadata]))

      expect(described_class.build_options(service_params)).to be_eql(expected_export_options)
    end

    it 'asset_type_export should return export options' do
      allow(Workspace).to receive(:single_workspace_mode).and_return(true)
      service_params = cloud_inventory_asset_type_export_params(ci_type_id: Cmdb::CiType.cloud.id, subtree: false)
      columns_workspace_hash = columns_workspace_hash(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
      columns_arr = asset_export_columns_builder(service_params[:export_fields].keys, [])
      expected_export_options = asset_export_options(columns_workspace_hash: columns_workspace_hash, columns: columns_arr, asset_type: { id: nil, name: "all_cloud_assets", is_child_type_included: false})

      expect(described_class.build_options(service_params)).to be_eql(expected_export_options)
    end
  end
end
