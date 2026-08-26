class Sandbox::Transformer::DepartmentFormFieldDataTransformer

  include Sandbox::Constants
  include Sandbox::Helper::FieldDataTransformerHelper

  def transform_data(hash_data, import_mapper_info)
    operation = instance_variable_get("@operation")
    transform_field_data_col_name(hash_data, DEPARTMENT_FORM_MODEL) if OPERATION_ADDED.eql?(operation)
  end

  def transform_rs_data(model_obj, rs_import_info)
    mapper_data = @import_column_mapper[DEPARTMENT_FORM_MODEL]
    mapper_data.each do |prod_column, sb_column|
      model_obj.safe_send(:write_attribute, sb_column, @prod_record.read_attribute(prod_column))
    end
  end
end