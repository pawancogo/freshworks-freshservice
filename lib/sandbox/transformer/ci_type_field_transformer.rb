class Sandbox::Transformer::CiTypeFieldTransformer
  include Sandbox::Constants

  def transform_data(hash_data, import_mapper_info)
    @import_mapper_info = import_mapper_info
    return unless @operation.eql?(OPERATION_ADDED)
    safe_send("handle_#{@mod.underscore.split('/').last}_transformation", hash_data)
  end

  def transform_rs_data(model_obj, rs_import_info)
    klass_name = model_obj.class.name
    parent_model = klass_name.eql?(CMDB_CI_TYPE_FIELD_MODEL) ? CMDB_CI_TYPE_MODEL : CMDB_CI_TYPE_FIELD_MODEL
    handle_name_transformation(model_obj, parent_model)
  end

  private

  def handle_ci_type_field_transformation(hash_data)
    handle_column_transformation(hash_data, hash_data[:name].split('_').pop) unless Account.current.sandbox_assets?
    handle_name_transformation(hash_data, CMDB_CI_TYPE_MODEL)
  end

  def handle_nested_field_transformation(hash_data)
    # temp fix need to check why @ci_type_map is nil
    @ci_type_map = {} if @ci_type_map.blank?
    handle_column_transformation(hash_data, @ci_type_map[hash_data[:name].split('_').pop]) unless Account.current.sandbox_assets?
    handle_name_transformation(hash_data, CMDB_CI_TYPE_FIELD_MODEL)
  end

  def handle_name_transformation(hash_data, parent_model)
    name_as_array = hash_data[:name].split('_')
    parent_item_id = name_as_array.pop.to_i
    new_parent_item_id_pk = @import_mapper_info.dig(parent_model.to_sym, parent_item_id)
    return unless new_parent_item_id_pk.present?
    new_name = name_as_array.push(new_parent_item_id_pk).join('_')
    hash_data[:name] = new_name
  end

  def handle_column_transformation(hash_data, ci_type_id)
    return if Thread.current[:account_clone] || Thread.current[:v2_diff] || Thread.current[:sandbox_pk_transform]
    col_type = (@mod.eql?(CMDB_NESTED_FIELD_MODEL) || hash_data[:col_type].eql?('dropdown')) ? 'text' : hash_data[:col_type]
    hash_data[:column_name] = @available_ci_field_columns[ci_type_id][col_type].shift
  end
end
