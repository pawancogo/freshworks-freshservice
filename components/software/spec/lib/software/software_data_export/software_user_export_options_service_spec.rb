# frozen_string_literal: true
require_relative '../../../spec_helper'
RSpec.describe Software::SoftwareDataExport::SoftwareUserExportOptionsService do
  include Cmdb::CmdbTestHelper
  include Software::SoftwareDataExport::ExportOptionsServiceHelper

  before do
    create_cmdb_application_form
    @test_application = create_cmdb_application(name: "test-#{Time.now.to_i}", status: Cmdb::Application::STATUS_CODES.key(:managed), managed_by_id: User.first.id, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
  end

  let(:software_user_export_params) do
    {
      export_type: 'application_users',
      application_id: "#{@test_application.id}",
      client_ip: '127.0.0.1'
    }
  end

  let(:export_options_service_params) do
    {
       export_columns: Software::ExportColumnsProvider.call({account: @account, user: @agent, export_params: software_user_export_params})
    }.merge(software_user_export_params)
  end

  it 'should log error and return empty hash if exception has occurrred' do
    allow_any_instance_of(Software::SoftwareDataExport::SoftwareUserExportOptionsBuilder).to receive(:build_export_options).and_raise(StandardError)
    expect(Rails.logger).to receive(:error).with(/Exception on building options for software user export for account_id/).at_least(:once)

    expect(described_class.build_options(export_options_service_params)).to be_eql({})
  end

  it 'should return export options on single workspace mode' do
    columns_workspace_hash = columns_workspace_hash(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
    columns_arr = export_columns_builder(export_options_service_params[:export_columns])

    expected_export_options = software_user_export_options(@test_application, columns_workspace_hash: columns_workspace_hash, columns: columns_arr)

    expect(described_class.build_options(export_options_service_params)).to be_eql(expected_export_options)
  end

  it 'should return export options on multi workspace mode' do
    allow(Workspace).to receive(:single_workspace_mode).and_return(false)
    columns_workspace_hash = columns_workspace_hash(@test_application.workspace_id)
    columns_arr = export_columns_builder(export_options_service_params[:export_columns])
    expected_export_options = software_user_export_options(@test_application, columns_workspace_hash: columns_workspace_hash, columns: columns_arr)

    expect(described_class.build_options(export_options_service_params)).to be_eql(expected_export_options)
  end

  it 'should return export options with empty column_workspace for msp_plugin feature account' do
    allow_any_instance_of(Account).to receive(:features_included?).and_call_original
    allow_any_instance_of(Account).to receive(:features_included?).with(:msp_plugin).and_return(true)
    columns_arr = export_columns_builder(export_options_service_params[:export_columns])
    expected_export_options = software_user_export_options(@test_application, columns: columns_arr, columns_workspace_hash: {})

    expect(described_class.build_options(export_options_service_params)).to be_eql(expected_export_options)
  end

  it 'should return export options if invalid application id is passed' do
    allow(Workspace).to receive(:single_workspace_mode).and_return(false)
    columns_workspace_hash = columns_workspace_hash(nil)
    columns_arr = export_columns_builder(export_options_service_params[:export_columns])
    expected_export_options = software_user_export_options(nil, columns_workspace_hash: columns_workspace_hash, columns: columns_arr)
    invalid_app_id = Cmdb::Application.maximum(:id) + 1000
    service_params = export_options_service_params.clone
    service_params[:application_id] = "#{invalid_app_id}"

    expect(described_class.build_options(service_params)).to be_eql(expected_export_options)
  end

  it 'push_to_central_v2? should return true' do
    expect(described_class.new({}).push_to_central_v2?).to be_truthy
  end

end
