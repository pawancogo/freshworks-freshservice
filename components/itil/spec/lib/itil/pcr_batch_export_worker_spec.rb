# frozen_string_literal: true
require_relative '../../spec_helper'
require(Rails.root.join('components/itil/spec/helpers/itil/pcr_advanced_export_helper.rb'))

RSpec.describe Itil::PcrBatchExportWorker do
  include ::Itil::PcrAdvancedExportHelper
  include AttachmentHelper

  describe 'PCR Batch Export' do
    Itil::PcrAdvancedExportHelper::ADVANCED_FILTER_SUPPORTED_MODULES.each do |module_name|
      after(:all) do
        @export_params = nil
      end

      before(:each) do
        @agent.make_current
        stub_attachment_virus_check
        stub_request(:post, %r{mailservice-internal\.email-stag\.com/api/v1/antivirus/scan}).to_return(status: 200, body: '{"has_virus": false}', headers: {})
        stub_request(:put, /fs-attachment-test\.s3\.amazonaws\.com/).to_return(status: 200, body: '', headers: {})
        stub_request(:post, /fs-attachment-test\.s3\.amazonaws\.com/).to_return(status: 200, body: '', headers: {})
        stub_request(:get, /fs-attachment-test\.s3\.amazonaws\.com/).to_return(status: 200, body: '', headers: {})
      end

      %w(csv xls xlsx).each do |format|
        it "should export #{module_name.pluralize} data without skip_fields_check and with #{format} format" do
          export_params = export_payload(format, { 'subject' => 'Subject', 'status_name' => 'Status', 'description' => 'Description', 'updated_at' => 'Last Updated Time' })
          export_params.delete(:skip_fields_check)
          data_export = Account.current.data_exports.new(source: DataExport::EXPORT_TYPE[module_name.to_sym], user_id: User.current.try(:id), status: DataExport::EXPORT_STATUS[:started])
          data_export.save
          export_params.merge!(page: 1, per_page: 100, batch_size: 1, batch_pages: 1, data_export_id: data_export.id, batch: 1, export_type: module_name)
          stub_search_response(module_name)
          described_class.new(export_params).export_itil_data
        ensure
          data_export&.destroy
        end

        it "should export #{module_name.pluralize} data with #{format} format" do
          export_params = export_payload(format)
          data_export = Account.current.data_exports.new(source: DataExport::EXPORT_TYPE[module_name.to_sym], user_id: User.current.try(:id), status: DataExport::EXPORT_STATUS[:started])
          data_export.save
          export_params.merge!(page: 1, per_page: 100, batch_size: 1, batch_pages: 1, data_export_id: data_export.id, batch: 1, export_type: module_name)
          stub_search_response(module_name)
          described_class.new(export_params).export_itil_data
        ensure
          data_export&.destroy
        end

        it "should export #{module_name.pluralize} data with #{format} format and clear the batch status key" do
          export_params = export_payload(format)
          data_export = Account.current.data_exports.new(source: DataExport::EXPORT_TYPE[module_name.to_sym], user_id: User.current.try(:id), status: DataExport::EXPORT_STATUS[:started])
          data_export.save
          export_params.merge!(page: 1, per_page: 100, batch_size: 1, batch_pages: 1, data_export_id: data_export.id, batch: 1, export_type: module_name)
          stub_search_response(module_name)
          described_class.new(export_params).export_itil_data
          expect(BaseRedis::SpamWatcher.get_full_hash(data_export.itil_export_batch_status_hash)).to be_eql({})
        end

        it "should export multiple batches #{module_name.pluralize} data with #{format} format" do
          export_params = export_payload(format)
          data_export = Account.current.data_exports.new(source: DataExport::EXPORT_TYPE[module_name.to_sym], user_id: User.current.try(:id), status: DataExport::EXPORT_STATUS[:started])
          data_export.save
          export_params.merge!(page: 2, per_page: 100, batch_size: 2, batch_pages: 1, data_export_id: data_export.id, batch: 2, export_type: module_name)
          stub_search_response(module_name)
          described_class.new(export_params).export_itil_data
        ensure
          data_export&.destroy
        end

        it "should finish when all batches are completed with #{format} format" do
          export_params = export_payload(format)
          data_export = Account.current.data_exports.new(source: DataExport::EXPORT_TYPE[module_name.to_sym], user_id: User.current.try(:id), status: DataExport::EXPORT_STATUS[:started])
          data_export.save
          export_params.merge!(page: 2, per_page: 100, batch_size: 2, batch_pages: 1, data_export_id: data_export.id, batch: 2, export_type: module_name)
          stub_search_response(module_name)
          batch_key = 'ItilBatchExport_1'
          BaseRedis::SpamWatcher.add_to_hash(data_export.itil_export_batch_status_hash, batch_key, DataExport::TICKET_BATCH_EXPORT_STATUS[:started])
          described_class.new(export_params).export_itil_data
        ensure
          data_export&.destroy
        end
      end

      it 'should support custom fields in export' do
        custom_nested_field = create_custom_field('release', { field_type: 'nested_field', label: 'nested_cust_field' })
        custom_dropdown_field = create_custom_field('release', { label: 'dd_cust_field' })
        custom_number_field = create_custom_field('release', { field_type: 'custom_number', label: 'number_cust_field' })
        export_params = export_payload('csv', { 'subject' => 'Subject', custom_nested_field.name => custom_nested_field.label, custom_dropdown_field.name => custom_dropdown_field.label })
        export_params.delete(:skip_fields_check)
        data_export = Account.current.data_exports.new(source: DataExport::EXPORT_TYPE[module_name.to_sym], user_id: User.current.try(:id), status: DataExport::EXPORT_STATUS[:started])
        data_export.save
        export_params.merge!(page: 1, per_page: 100, batch_size: 1, batch_pages: 1, data_export_id: data_export.id, batch: 1, export_type: module_name)
        stub_search_response(module_name)
        described_class.new(export_params).export_itil_data
      ensure
        data_export&.destroy
        custom_number_field&.destroy
        custom_dropdown_field&.destroy
        custom_nested_field&.destroy
      end

      it "should export multiple batches #{module_name.pluralize} data with missing file path" do
        export_params = export_payload
        data_export = Account.current.data_exports.new(source: DataExport::EXPORT_TYPE[module_name.to_sym], user_id: User.current.try(:id), status: DataExport::EXPORT_STATUS[:started])
        data_export.save
        export_params.merge!(page: 2, per_page: 100, batch_size: 2, batch_pages: 1, data_export_id: data_export.id, batch: 2, export_type: module_name)
        stub_search_response(module_name)
        allow(File).to receive(:exists?).and_return(true)
        described_class.new(export_params).export_itil_data
      ensure
        data_export&.destroy
      end

      it 'should finish when all batches are completed with missing file path' do
        export_params = export_payload
        data_export = Account.current.data_exports.new(source: DataExport::EXPORT_TYPE[module_name.to_sym], user_id: User.current.try(:id), status: DataExport::EXPORT_STATUS[:started])
        data_export.save
        export_params.merge!(page: 2, per_page: 100, batch_size: 2, batch_pages: 1, data_export_id: data_export.id, batch: 2, export_type: module_name)
        stub_search_response(module_name)
        allow(File).to receive(:exists?).and_return(true)
        batch_key = 'ItilBatchExport_1'
        BaseRedis::SpamWatcher.add_to_hash(data_export.itil_export_batch_status_hash, batch_key, DataExport::TICKET_BATCH_EXPORT_STATUS[:started])
        described_class.new(export_params).export_itil_data
      ensure
        data_export&.destroy
      end

      it 'should finish when all batches are completed with fetch from s3 failing' do
        export_params = export_payload
        data_export = Account.current.data_exports.new(source: DataExport::EXPORT_TYPE[module_name.to_sym], user_id: User.current.try(:id), status: DataExport::EXPORT_STATUS[:started])
        data_export.save
        export_params.merge!(page: 2, per_page: 100, batch_size: 2, batch_pages: 1, data_export_id: data_export.id, batch: 2, export_type: module_name)
        stub_search_response(module_name)
        allow_any_instance_of(described_class).to receive(:load_destination_file_path).and_raise(RestClient::Exception)
        described_class.new(export_params).export_itil_data
      ensure
        data_export&.destroy
      end

      it 'should fail with execption when export_file fails' do
        allow_any_instance_of(described_class).to receive(:export_file).and_raise(RestClient::Exception)
        export_params = export_payload
        data_export = Account.current.data_exports.new(source: DataExport::EXPORT_TYPE[module_name.to_sym], user_id: User.current.try(:id), status: DataExport::EXPORT_STATUS[:started])
        data_export.save
        export_params.merge!(page: 1, per_page: 100, batch_size: 1, batch_pages: 1, data_export_id: data_export.id, batch: 1, export_type: module_name)
        stub_search_response(module_name)
        described_class.new(export_params).export_itil_data
      ensure
        data_export&.destroy
      end
    end
  end

  describe 'Change Advanced Filters Export' do
    before do
      @agent.make_current
    end

    it 'should export change data with advanced filters and export fields' do
      export_params = export_payload('csv', change_export_fields.stringify_keys)
      data_export = Account.current.data_exports.new(source: DataExport::EXPORT_TYPE[:change], user_id: User.current.try(:id), status: DataExport::EXPORT_STATUS[:started])
      data_export.save
      export_params.merge!(page: 1, per_page: 100, batch_size: 1, batch_pages: 1, data_export_id: data_export.id, batch: 1, export_type: 'change')
      stub_search_response('change')
      described_class.new(export_params).export_itil_data
    end
  end

  private

  def change_export_fields
    {
      display_id: 'Change Id', subject: 'Subject', description: 'Description', status_name: 'Status', priority_name: 'Priority', impact_name: 'Impact',
      department_name: 'Department', requester_info: 'Requester', owner: 'Agent Name', group_name: 'Group', created_at: 'Created Time', risk_type: 'Risk',
      closed_at: 'Closed Time', updated_at: 'Last Updated Time', category: 'Category', sub_category: 'Sub-Category', item_category: 'Item',
      planned_start_date: 'Planned Start Date', planned_end_date: 'Planned End Date', change_type_name: 'Change Type',
      approval_status_name: 'Change Approval Status', change_window_name: 'Maintenance Window', plan__change_reason: 'Planning - Reason for Change',
      plan__change_impact: 'Planning - Impact', plan__change_plan: 'Planning - Rollout Plan', plan__backout_plan: 'Planning - Backout Plan',
      requester_location_name: 'Requester Location', requester_vip: 'Requester VIP', due_by: 'Due by Time'
    }
  end
end
