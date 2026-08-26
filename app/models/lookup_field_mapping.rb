class LookupFieldMapping < ApplicationRecord
  self.table_name = "lookup_field_mappings"

  belongs_to_account

  validates_presence_of :data_source, :item_id, :column_id, :module_id

end
