# frozen_string_literal: true
module Sandbox::Helper::FieldDataTransformerHelper
  def transform_field_data_col_name(hash_data, mod)
    mapper_data = @import_column_mapper[mod]
    return if mapper_data.blank?
    transformable_keys = mapper_data.keys & hash_data.keys
    transformed_key_list = []
    transformable_keys.each do |transformable_key|
      transformable_val = hash_data[transformable_key]
      while !transformed_key_list.include?(transformable_key) && mapper_data[transformable_key].present?
        transformed_key = mapper_data[transformable_key]
        temp = hash_data[transformed_key]
        hash_data[transformed_key] = transformable_val
        transformed_key_list << transformable_key
        hash_data[transformable_key] = nil unless mapper_data.value?(transformable_key)
        transformable_key = transformed_key
        transformable_val = temp
      end
    end
  end
end
