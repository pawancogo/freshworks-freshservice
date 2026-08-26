# frozen_string_literal: true
class Itil::ItTaskTextFieldData < ApplicationRecord
  self.table_name = 'itil_task_text_field_data'
  self.primary_key = :id
  belongs_to_account


  BLOB_COLUMNS = {
    blob: { limit: 25, column_name: 'gf_blob', start_index: 1 }
  }.freeze

  def blob
    read_attribute(:blob) || {}
  end

  def blob=(val)
    return unless val.is_a?(Hash)
    self[:blob] = val
  end

  stores_field_data parent_id: 'it_task_id', parent_class: 'Itil::ItTask', parent_name: 'it_task',
    form_id: 'it_task_form_id', form_class: 'Itil::ItTaskForm', form_name: 'it_task_form'

  def method_missing(method, *args, &block)
    begin
      super
    rescue NoMethodError, NameError => e
      return blob[method.to_s] if blob.key?(method.to_s)
      raise e
    end
  end

  def retrieve_serialized_blob(ff_field)
    # please dont be confused with the function name, the function actually meant for returning blob col name for
    # different blob col names in flexifield, since we have only 1 blob col, we can safely return :blob everytime
    (ff_field.starts_with?('cf_blob') || ff_field.starts_with?('gf_blob')) ? :blob : nil
  end

  private

  def get_dup_gf_values_along_with_cf_values(value_map)
    gf_and_cf_value_map_with_values_of_cf = Hash.new
    value_map.each do |column_name, value_to_be_assigned|
      next unless column_name.starts_with?('cf_')
      gf_and_cf_value_map_with_values_of_cf[column_name] = value_to_be_assigned
      gf_and_cf_value_map_with_values_of_cf[self.class.get_gf_attribute(column_name)] = value_to_be_assigned
    end
    gf_and_cf_value_map_with_values_of_cf
  end

  def use_gf_blob_values(value_map)
    value_map.each_with_object({}) do |pair, gf_and_cf_val_map_with_mocked_gf_col_values|
      column_name, value_present_in_db = pair
      next unless column_name.starts_with?('gf_')
      gf_and_cf_val_map_with_mocked_gf_col_values[column_name] = value_present_in_db
      gf_and_cf_val_map_with_mocked_gf_col_values[self.class.get_cf_attribute(column_name)] = value_present_in_db
    end
  end
end
