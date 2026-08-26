# frozen_string_literal: true
require_relative '../../spec_helper'

describe Cmdb::VendorsExporter do
  include Cmdb::VendorFieldsTestHelper
  include Cmdb::VendorsExporterTestHelper
  include Cmdb::VendorHelper
  include Cmdb::CmdbTestHelper
  include Itil::AdminHelper
  include AttachmentHelper

  let(:vendor) { create_itil_vendor }

  before(:each) do
    Portal.reset_current
    set_instance_variables(@account, @agent)
    create_new_vendor_form
    add_custom_fields
    Sidekiq::Worker.clear_all
    @account.data_exports.where(source: DataExport::EXPORT_TYPE[:vendor]).each(&:destroy)
  end

  it 'should export vendor data' do
    create_vendor
    expect_any_instance_of(DataExport).to receive(:failure!).never
    expected_choice = dropdown_choices.first[:value]
    exported_content = get_export_content(described_class.new(export_params_constructor(@start_date, @end_date, @agent)))

    actual_choice = exported_content.split("\n").last.split(',').last
    expect(expected_choice).to eq(actual_choice)
    exported_content =~ /#{vendor.name}/
  end

  it 'should send no data email with proper params' do
    expect_any_instance_of(DataExport).to receive(:failure!).never
    expect_any_instance_of(Export::Exporter).to receive(:send_no_export_data_email).once
    # this is to return empty ActiveRecord::AssociationRelation object
    expect_any_instance_of(Account).to receive(:itil_vendors).and_return(@account.itil_vendors.where('false'))

    described_class.new(export_params_constructor(@start_date, @end_date, @agent)).export
  end

  it 'should send export data email with proper params' do
    expect_any_instance_of(DataExport).to receive(:failure!).never
    expect_any_instance_of(Export::Exporter).to receive(:send_export_data_mail).once

    described_class.new(export_params_constructor(@start_date, @end_date, @agent)).export
  end
end
