class Sandbox::Transformer::ContactFieldDataTransformer

  include Sandbox::Constants
  include Sandbox::Helper::FieldDataTransformerHelper

  def transform_data(hash_data, import_mapper_info)
    hash_data[:cf_text_blob] = hash_data[:cf_text_blob].to_json if hash_data[:cf_text_blob].is_a?(Hash)
    transform_field_data_col_name(hash_data, CONTACT_FIELD_MODEL)
  end

  def transform_rs_data(model_obj, rs_import_info)
    mapper_data = @import_column_mapper[CONTACT_FIELD_MODEL]
    mapper_data.each do |prod_column, sb_column|
      model_obj.safe_send(:write_attribute, sb_column, @prod_record.read_attribute(prod_column))
    end
  end
end
