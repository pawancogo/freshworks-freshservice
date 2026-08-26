# frozen_string_literal: true
require_relative '../../../spec_helper'
RSpec.describe Software::SoftwareDataExport::SoftwareExportOptionsService do
  include Cmdb::CmdbTestHelper
  include Software::SoftwareDataExport::ExportOptionsServiceHelper

  before do
    create_cmdb_application_form
    @test_application = create_cmdb_application(name: "test-#{Time.now.to_i}", status: Cmdb::Application::STATUS_CODES.key(:managed), managed_by_id: User.first.id, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
  end

  let(:application_export_params_without_filter) do
    {
      export_type: 'applications',
      client_ip: '127.0.0.1',
      filter: "[]"
    }
  end

  let(:application_export_params_with_filter) do
    {
      export_type: 'applications',
      client_ip: '127.0.0.1',
      filter: "[{\"condition\":\"status_id\",\"operator\":\"is_in\",\"value\":\"managed\"}]"
    }
  end

  let(:application_export_params_with_workspace_filter) do
    {
      export_type: 'applications',
      client_ip: '127.0.0.1',
      filter: "[{\"condition\":\"workspace_id\",\"operator\":\"is_in\",\"value\":\"#{Workspace::PRIMARY_WORKSPACE_DISPLAY_ID}\"}]"
    }
  end

  def export_options_service_params(export_params)
    {
      export_columns: Software::ExportColumnsProvider.call({account: @account, user: @agent, export_params: export_params})
    }.merge(export_params)
  end

  it 'should log error and return empty hash if exception has occurrred' do
    service_params = export_options_service_params(application_export_params_without_filter)
    allow_any_instance_of(Software::SoftwareDataExport::SoftwareExportOptionsBuilder).to receive(:build_export_options).and_raise(StandardError)
    expect(Rails.logger).to receive(:error).with(/Exception on building options for software export for account_id/).at_least(:once)

    expect(described_class.build_options(service_params)).to be_eql({})
  end

  it 'should return export options on single workspace mode without additional filters applied' do
    service_params = export_options_service_params(application_export_params_without_filter)
    columns_workspace_hash = columns_workspace_hash(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
    columns_arr = export_columns_builder(service_params[:export_columns])
    expected_export_options = software_export_options(columns_workspace_hash: columns_workspace_hash, columns: columns_arr)

    expect(described_class.build_options(service_params)).to be_eql(expected_export_options)
  end

  it 'should return export options on single workspace mode with additional filters applied' do
    service_params = export_options_service_params(application_export_params_with_filter)
    columns_workspace_hash = columns_workspace_hash(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
    columns_arr = export_columns_builder(service_params[:export_columns])
    expected_export_options = software_export_options(columns_workspace_hash: columns_workspace_hash, columns: columns_arr, is_additional_filter_applied: true)

    expect(described_class.build_options(service_params)).to be_eql(expected_export_options)
  end

  it 'should return export options on multi workspace mode without additional filters applied' do
    allow(Workspace).to receive(:single_workspace_mode).and_return(false)
    service_params = export_options_service_params(application_export_params_without_filter)
    columns_workspace_hash = columns_workspace_hash(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    columns_arr = export_columns_builder(service_params[:export_columns])
    expected_export_options = software_export_options(columns_workspace_hash: columns_workspace_hash, columns: columns_arr)

    expect(described_class.build_options(service_params)).to be_eql(expected_export_options)
  end

  it 'should return export options on multi workspace mode with workspace filter applied' do
    allow(Workspace).to receive(:single_workspace_mode).and_return(false)
    service_params = export_options_service_params(application_export_params_with_workspace_filter)
    columns_workspace_hash = columns_workspace_hash(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
    columns_arr = export_columns_builder(service_params[:export_columns])
    expected_export_options = software_export_options(columns_workspace_hash: columns_workspace_hash, columns: columns_arr, is_additional_filter_applied: true)

    expect(described_class.build_options(service_params)).to be_eql(expected_export_options)
  end

  it 'should return export options with empty column_workspace for msp_plugin feature account' do
    service_params = export_options_service_params(application_export_params_without_filter)
    columns_arr = export_columns_builder(service_params[:export_columns])
    expected_export_options = software_export_options(columns_workspace_hash: {}, columns: columns_arr)
    allow_any_instance_of(Account).to receive(:features_included?).and_call_original
    allow_any_instance_of(Account).to receive(:features_included?).with(:msp_plugin).and_return(true)

    expect(described_class.build_options(service_params)).to be_eql(expected_export_options)
  end

  it 'should return export options with custom fields of application in the columns' do
    custom_field_hash = { label: "test_boolean_#{Time.now.to_i}", type:ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_checkbox], default: false, required: false }
    custom_field = @account.cmdb_application_form.create_field(custom_field_hash)
    service_params = export_options_service_params(application_export_params_without_filter)
    columns_workspace_hash = columns_workspace_hash(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
    columns_arr = export_columns_builder(service_params[:export_columns])
    expected_export_options = software_export_options(columns_workspace_hash: columns_workspace_hash, columns: columns_arr)

    actual_export_options = described_class.build_options(service_params)
    expect(actual_export_options).to be_eql(expected_export_options)
    expect(actual_export_options[:columns].select { |field| !field[:is_default] }).not_to be_empty
  ensure
    @account.cmdb_application_form.delete_field(custom_field.id)
  end

  it 'push_to_central_v2? should return true' do
    expect(described_class.new({}).push_to_central_v2?).to be_truthy
  end

end
