#frozen_string_literal: true
class Itil::VendorTextFieldData < ApplicationRecord

  self.table_name = "itil_vendor_text_field_data"
  
  belongs_to_account

  BLOB_COLUMNS = {
    blob: { limit: 60, column_name: 'cf_blob', start_index: 1 }
  }.freeze

  serialize :blob

  stores_field_data parent_id: 'vendor_id', parent_class: 'Itil::Vendor', parent_name: 'vendor',
    form_id: 'vendor_form_id', form_class: 'Itil::VendorForm', form_name: 'vendor_form'

end
