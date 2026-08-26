#frozen_string_literal: true

class Pom::PurchaseOrderTextFieldData < ApplicationRecord

  self.table_name = "purchase_order_text_field_data"

  belongs_to_account

  BLOB_COLUMNS = {
    blob: { limit: 110, column_name: 'cf_blob', start_index: 1 }
  }.freeze

  serialize :blob

  stores_field_data parent_id: 'purchase_order_id', parent_class: 'Pom::PurchaseOrder', parent_name: 'purchase_order',
    form_id: 'purchase_order_form_id', form_class: 'Pom::PurchaseOrderForm', form_name: 'purchase_order_form'

end
