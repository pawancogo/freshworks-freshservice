# frozen_string_literal: true
require_relative '../../../spec_helper'
RSpec.describe Software::SoftwareDataExport::AssetInstallationExportOptionsService do
  include Cmdb::CmdbTestHelper
  include Software::SoftwareDataExport::ExportOptionsServiceHelper

  let(:test_config_item) { create_config_item(ci_type_id: Cmdb::CiType.services.id) }

  let(:asset_installation_export_params) do
    {
      export_type: 'asset_installations',
      asset_id: test_config_item.display_id,
      client_ip: '127.0.0.1'
    }
  end

  let(:export_options_service_params) do
    {
       export_columns: Software::ExportColumnsProvider.call({account: @account, user: @agent, export_params: asset_installation_export_params})
    }.merge(asset_installation_export_params)
  end


  it 'should log error and return empty hash if exception has occurrred' do
    allow_any_instance_of(Software::SoftwareDataExport::AssetInstallationExportOptionsBuilder).to receive(:build_export_options).and_raise(StandardError)
    expect(Rails.logger).to receive(:error).with(/Exception on building options for asset installation export for account_id/).at_least(:once)

    expect(described_class.build_options(export_options_service_params)).to be_eql({})
  end

  it 'should return export options on single workspace mode' do
    columns_workspace_hash = columns_workspace_hash(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
    expected_export_options = asset_installation_export_options(test_config_item, columns_workspace_hash: columns_workspace_hash)

    expect(described_class.build_options(export_options_service_params)).to be_eql(expected_export_options)
  end

  it 'should return export options on multi workspace mode' do
    allow(Workspace).to receive(:single_workspace_mode).and_return(false)
    columns_workspace_hash = columns_workspace_hash(test_config_item.workspace_id)
    expected_export_options = asset_installation_export_options(test_config_item, columns_workspace_hash: columns_workspace_hash)

    expect(described_class.build_options(export_options_service_params)).to be_eql(expected_export_options)
  end

  it 'should return export options with empty column_workspace for msp_plugin feature account' do
    allow_any_instance_of(Account).to receive(:features_included?).and_call_original
    allow_any_instance_of(Account).to receive(:features_included?).with(:msp_plugin).and_return(true)
    expected_export_options = asset_installation_export_options(test_config_item, columns_workspace_hash: {})

    expect(described_class.build_options(export_options_service_params)).to be_eql(expected_export_options)
  end

  it 'should return export options if invalid asset id is passed' do
    allow(Workspace).to receive(:single_workspace_mode).and_return(false)
    columns_workspace_hash = columns_workspace_hash(nil)
    expected_export_options = asset_installation_export_options(nil, columns_workspace_hash: columns_workspace_hash)
    invalid_asset_id = Cmdb::ConfigItem.maximum(:display_id) + 1000
    service_params = export_options_service_params.clone
    service_params[:asset_id] = invalid_asset_id

    expect(described_class.build_options(service_params)).to be_eql(expected_export_options)
  end

  it 'push_to_central_v2? should return true' do
    expect(described_class.new({}).push_to_central_v2?).to be_truthy
  end

end
