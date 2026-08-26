class LookupFieldValue < ApplicationRecord

  
  self.table_name = 'lookup_field_values'
  self.primary_key = :id

  belongs_to_account

  # object_id will be the id of the item in case of service catalog items.
  # module_id will be the value from lookup_supported_modules constants

  def model_changes
    @lookup_field_changes || {}
  end

  def value_model_changes
    model_changes.select { |k, _v| k.include?('lf_bigint_'.freeze) }
  end

  def set_model_changes
    @lookup_field_changes = changes
  end
end
