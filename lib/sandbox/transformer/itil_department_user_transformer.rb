class Sandbox::Transformer::ItilDepartmentUserTransformer

  include Sandbox::Constants

  def transform_data(hash_data, import_mapper_info)
    operation = instance_variable_get("@operation")
    handle_field_transformation(hash_data,import_mapper_info)
  end

  private
  
  def handle_field_transformation(hash_data, import_mapper_info)
    department_id = hash_data[:department_id]
    hash_data[:department_id] = @import_mapper_info[:Department][department_id] if @import_mapper_info[:Department][department_id]
    user_id = hash_data[:user_id]
    hash_data[:user_id] = @import_mapper_info[:User][user_id] if @import_mapper_info[:User][user_id]
  end


end