# frozen_string_literal: true
module Cmdb
  module VendorsExporterTestHelper
    def create_new_vendor_form
      account = Account.current
      account.vendor_form.destroy if account.vendor_form
      vendor_form = Itil::VendorForm.new(name: 'Default Vendor Form', fields: vendor_default_fields)
      vendor_form.save!
      account.reload
    end

    def export_params_constructor(start_date, end_date, agent)
      {
        exporter_type: 'vendor',
        export_type: 'vendor',
        format: 'csv',
        export_fields: {
          name: 'Name',
          primary_contact: 'Contact Name',
          phone: 'Phone',
          mobile: 'Mobile',
          email: 'Email',
          description: 'Description',
          address: 'Address',
          country: 'Country',
          state: 'State',
          city: 'City',
          zip: 'ZipCode',
          cf_custom_dropdown: 'Custom dropdown'
        }.stringify_keys,
        start_date: start_date,
        end_date: end_date,
        notice_message: 'Your Vendors data will be sent to your email shortly!',
        current_user_id: agent.id
      }
    end

    def set_instance_variables(account, agent)
      account.make_current
      agent.make_current
      @start_date = DateTime.now.to_time.utc.iso8601
      @end_date = (DateTime.now + 1).to_time.utc.iso8601
    end

    def create_vendor
      vendor.attributes = {
        description: vendor.description + "\u00A0",
        custom_field: {
          cf_custom_dropdown: '1'
        }
      }
      vendor.save!
      vendor.address.delete
    end

    def get_export_content(exporter)
      %w(initialize_params init_current_account init_workspace_context set_current_user check_and_create_export).each do |method_name|
        exporter.safe_send(method_name)
      end
      exporter.safe_send(:export_file)[:file_string]
    end
  end
end
