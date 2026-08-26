# frozen_string_literal: true
require_relative '../../../spec_helper'

RSpec.describe Software::SoftwareDataExport::SoftwareInstallationExportOptionsBuilder do
  include Cmdb::CmdbTestHelper

  let(:test_application) { create_cmdb_application(name: 'Test App') }
  let(:account) { Account.current }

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

  let(:software_export_params) do
    {
      application_id: test_application.id,
      export_columns: export_columns,
      active_filter_id: 'all_users',
      active_filter_name: 'All Users',
      is_additional_filter_applied: false
    }
  end

  describe '#initialize' do
    it 'should set the correct instance variables' do
      builder = described_class.new(software_export_params)

      expect(builder.workspace_id).to eq(test_application.workspace_id)
      expect(builder.export_columns).to eq(export_columns)
      expect(builder.application).to eq(test_application)
    end

    it 'should use PRIMARY_WORKSPACE_DISPLAY_ID in single workspace mode' do
      allow(Workspace).to receive(:single_workspace_mode).and_return(true)

      builder = described_class.new(software_export_params)
      expect(builder.workspace_id).to eq(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
    end

    it 'should handle nil application gracefully' do
      params = software_export_params.merge(application_id: nil)
      builder = described_class.new(params)

      expect(builder.application).to be_nil
    end
  end

  describe '#build_export_options' do
    let(:builder) { described_class.new(software_export_params) }

    it 'should build complete export options' do
      result = builder.build_export_options

      expect(result).to include(
        filter_view: {},
        workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
        software: {
          id: test_application.id,
          name: test_application.name
        }
      )

      expect(result[:columns_workspace][:display_id]).to eq(test_application.workspace_id)
    end
  end

  describe '#build_columns' do
    let(:builder) { described_class.new(software_export_params) }

    it 'should return empty array when export_columns is nil' do
      allow(builder).to receive(:export_columns).and_return(nil)
      expect(builder.send(:build_columns)).to eq([])
    end

    it 'should build columns correctly' do
      expected_columns = [
        { is_default: true, name: 'name' },
        { is_default: true, name: 'email' },
        { is_default: false, label: 'Custom Field 1' }
      ]

      expect(builder.send(:build_columns)).to match_array(expected_columns)
    end

    it 'should handle empty column arrays' do
      params = software_export_params.merge(
        export_columns: { default_fields: [], custom_fields: [] }
      )
      builder = described_class.new(params)

      expect(builder.send(:build_columns)).to eq([])
    end
  end

  describe '#build_software_detail' do
    let(:builder) { described_class.new(software_export_params) }

    it 'should build software details correctly' do
      expected_details = {
        id: test_application.id,
        name: test_application.name
      }

      expect(builder.send(:build_software_detail)).to eq(expected_details)
    end

    it 'should handle for multiworkspace mode' do
      allow(Workspace).to receive(:single_workspace_mode).and_return(false)
      params = software_export_params
      builder = described_class.new(params)
      expected_details = {
        id: test_application.id,
        name: test_application.name
      }

      expect(builder.send(:build_software_detail)).to eq(expected_details)
    end
  end

  describe '#build_additional_options' do
    let(:builder) { described_class.new(software_export_params) }

    it 'should build additional options correctly' do
      result = builder.send(:build_additional_options)

      expect(result).to include(
        filter_view: {},
        workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      )
      expect(result[:columns_workspace]).to be_present
      expect(result[:software]).to be_present
    end
  end
end
