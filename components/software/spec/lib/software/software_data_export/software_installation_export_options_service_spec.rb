# frozen_string_literal: true
require_relative '../../../spec_helper'

RSpec.describe Software::SoftwareDataExport::SoftwareInstallationExportOptionsService do
  include Cmdb::CmdbTestHelper
  include Software::SoftwareDataExport::ExportOptionsServiceHelper

  let(:test_application) { create_cmdb_application(name: 'Test App') }

  let(:software_installation_export_params) do
    {
      export_type: 'application_installation',
      active_filter_id: 'all_users',
      active_filter_name: 'All Users',
      is_additional_filter_applied: false,
      client_ip: '127.0.0.1',
      application_id: test_application.id
    }
  end

  let(:export_columns) do
    {
      default_fields: [
        { value: 'name', label: 'Name' },
        { value: 'email', label: 'Email' }
      ],
      custom_fields: [
        { value: 'custom1', label: 'Custom Field 1' }
      ]
    }
  end

  let(:export_options_service_params) do
    {
      export_columns: export_columns
    }.merge(software_installation_export_params)
  end

  it 'should log error and return empty hash if exception has occurred' do
    allow_any_instance_of(Software::SoftwareDataExport::SoftwareInstallationExportOptionsBuilder)
      .to receive(:build_export_options).and_raise(StandardError)
    expect(described_class.build_options(export_options_service_params)).to be_eql({})
  end

  it 'should use default values for missing parameters' do
    params = export_options_service_params.except(:active_filter_id, :active_filter_name, :is_additional_filter_applied)
    expected_options = {
      filter_view: {},
      columns_workspace: kind_of(Hash),
      workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
      software: {
        id: test_application.id,
        name: test_application.name
      }
    }

    result = described_class.build_options(params)
    expect(result[:software]).to eq(expected_options[:software])
    expect(result[:format]).to eq('csv')
  end

  context 'with workspace modes' do
    it 'should use PRIMARY_WORKSPACE_DISPLAY_ID in single workspace mode' do
      allow(Workspace).to receive(:single_workspace_mode).and_return(true)

      result = described_class.build_options(export_options_service_params)
      expect(result[:columns_workspace][:display_id]).to eq(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
    end

    it 'should use application workspace_id in multi workspace mode' do
      allow(Workspace).to receive(:single_workspace_mode).and_return(false)

      result = described_class.build_options(export_options_service_params)
      expect(result[:columns_workspace][:display_id]).to eq(test_application.workspace_id)
    end
  end

  it 'should build correct columns structure' do
    result = described_class.build_options(export_options_service_params)

    expected_columns = [
      { is_default: true, name: 'name' },
      { is_default: true, name: 'email' },
      { is_default: false, label: 'Custom Field 1' }
    ]

    expect(result[:columns]).to match_array(expected_columns)
  end

  it 'should handle missing application_id gracefully' do
    params = export_options_service_params.merge(application_id: nil)
    result = described_class.build_options(params)

    expect(result[:software]).to be_nil
  end

  it 'push_to_central_v2? should return true' do
    expect(described_class.new({}).push_to_central_v2?).to be_truthy
  end

  it 'should return correct additional_keys' do
    expected_keys = [:filter_view, :columns_workspace, :workspace_id, :software]
    expect(described_class.new({}).additional_keys).to eq(expected_keys)
  end
end
