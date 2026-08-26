#frozen_string_literal: true
class Itil::VendorFieldData < ApplicationRecord

  self.table_name = "itil_vendor_field_data"

  belongs_to_account

  stores_field_data parent_id: 'vendor_id', parent_class: 'Itil::Vendor', parent_name: 'vendor',
    form_id: 'vendor_form_id', form_class: 'Itil::VendorForm', form_name: 'vendor_form'

end
