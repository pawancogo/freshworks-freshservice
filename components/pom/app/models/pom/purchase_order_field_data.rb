#frozen_string_literal: true
class Pom::PurchaseOrderFieldData < ApplicationRecord

  self.table_name = "purchase_order_field_data"

  belongs_to_account

  stores_field_data parent_id: 'purchase_order_id', parent_class: 'Pom::PurchaseOrder', parent_name: 'purchase_order',
    form_id: 'purchase_order_form_id', form_class: 'ServiceForm', form_name: 'purchase_order_form'

end
