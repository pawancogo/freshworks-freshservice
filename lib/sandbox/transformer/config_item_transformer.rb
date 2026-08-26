# frozen_string_literal: true

class Sandbox::Transformer::ConfigItemTransformer
  include Sandbox::Utils

  def transform_pre_creation_data(model_data)
    return {} unless Account.current.sandbox_assets?
    account_id = Account.current.id
    replace_account_id(model_data, 'alias_name', account_id)
  end

  def transform_data(hash_data, import_mapper_info)
    return {} unless Account.current.sandbox_assets?
    @import_mapper_info = import_mapper_info
    transform_blank_data(hash_data)
    transform_display_id(hash_data) if @mod.eql?(CMDB_CONFIG_ITEM_MODEL) && @operation.eql?(OPERATION_ADDED)
    return if @mod.eql?(CMDB_CONFIG_ITEM_MODEL)
    @ci_type_id_mapper = @import_mapper_info[:"Cmdb::CiType"].invert
    hash_data = transform_config_item_column_name(hash_data) if column_tranformable?
    hash_data
  end

  def transform_display_id(hash_data)
    return if Thread.current[:v2_diff]
    hash_data[:display_id] = $redis_others.incr(Redis::RedisKeys.key(:asset_display_id, Account.current.id))
    hash_data
  end

  def transform_diff_calculation_data(model_data)
    return {} unless Account.current.sandbox_assets?
    account_id = Account.current.prod_account_id
    replace_account_id(model_data, 'alias_name', account_id)
  end

  def transform_diff_creation_data(diff_hash, model_class)
    return {} unless Account.current.sandbox_assets?
    return diff_hash unless diff_hash.dig(model_class.underscore, :conflict).presence
    ci_type_id_changed = []
    diff_hash[model_class.underscore][:conflict].each do |filename, data|
      next unless data.dig(:ci_type_id).presence
      ci_type_id_changed << get_id_from_file(filename)
      diff_hash[model_class.underscore][:conflict].delete(filename)
    end
    delete_dependent_data(diff_hash, model_class, ci_type_id_changed)
    diff_hash
  end

  def delete_dependent_data(diff_hash, model_class, ci_type_id_changed)
    (CMDB_CONFIG_FIELD_DATA & diff_hash.keys).each do |key|
      diff_hash[key].each do |_operation, model_data|
        model_data.each do |file_name, _data|
          parent_id = get_parent_id_from_file(file_name)
          model_data.delete(file_name) if ci_type_id_changed.include?(parent_id)
        end
      end
    end
  end

  def replace_account_id(model_data, field_name,  account_id)
    original_value = model_data[field_name]
    return model_data if original_value.blank?
    col_items = original_value.split('_')[0..-2].push(account_id)
    transformed_value = col_items.join('_')
    model_data[field_name] = transformed_value
    model_data
  end

  def transform_blank_data(hash_data)
    MODEL_DECIMAL_FIELDS[@mod].each do |column|
      column = column.to_sym
      hash_data[column] = hash_data[column].presence if hash_data.key?(column)
    end
    hash_data
  end

  def transform_config_item_column_name(hash_data)
    config_item_id = config_item_id(hash_data)
    config_item = Account.current.config_items.find_by(id: config_item_id)
    return hash_data unless config_item.ci_type_id.presence
    ci_type = config_item.ci_type
    table_name_ci_type_mapper = config_item_ancestory_mapper(ci_type)
    table_name = get_model_class(@mod).table_name
    old_ci_type_id = table_name_ci_type_mapper[table_name].presence || config_item.ci_type_id
    new_ci_type_id = @ci_type_id_mapper[old_ci_type_id].presence || old_ci_type_id
    return hash_data if old_ci_type_id.eql?(new_ci_type_id)
    hash_data = transformed_column_data(hash_data, new_ci_type_id, table_name)
    hash_data
  end

  def transformed_column_data(hash_data, new_ci_type_id, table_name)
    column_value_mapper = {}
    original_hash_data = hash_data.dup
    hash_data.each do |col_name, value|
      if col_name.eql?(:ci_type_id)
        hash_data[col_name] = @import_mapper_info[:"Cmdb::CiType"][value].presence || value
      else
        lookup_id = "#{new_ci_type_id}/#{col_name}"
        new_pk = @field_ff_transform_mapper[table_name.to_sym][lookup_id]
        if new_pk.present?
          new_pk = new_pk.to_s.split('/').last.to_sym
          next if col_name.eql?(new_pk)
          hash_data[new_pk.to_sym] = original_hash_data[col_name]
          hash_data[col_name] = boolean_column?(col_name) ? false : nil
        else
          hash_data[col_name] = value
        end
      end
    end
    hash_data
  end

  def config_item_id(hash_data)
    return hash_data[:config_item_id] if @operation.eql?(:added)
    model = get_model_class(@mod).where(account_id: Account.current.id, id: @id).last
    return nil unless model.presence
    sb_pk = model.config_item_id
    @import_mapper_info[:"Cmdb::ConfigItem"][sb_pk].presence ? @import_mapper_info[:"Cmdb::ConfigItem"][sb_pk] : sb_pk
  end

  def boolean_column?(column_name)
    column_name.to_s.split('_').first.eql?('boolean')
  end

  def column_tranformable?
    Sandbox::Constants::CMDB_FIELD_DATA_MODEL_MAPPING.value?(@mod) && (@operation.eql?(:added) || @operation.eql?(:modified))
  end

  def config_item_ancestory_mapper(ci_type)
    table_name_ci_type_mapper = {}
    table_name_ci_type_mapper["cmdb_ci_level_#{ci_type.ancestry_depth}_fields}"] = ci_type.id
    return table_name_ci_type_mapper if ci_type.ancestry_depth.eql?(0)
    ci_type_ancestory_mapper = ci_type.ancestry.split('/')
    ci_type_ancestory_mapper.each_with_index do |ances_id, index|
      table_name_ci_type_mapper["cmdb_ci_level_#{index}_fields"] = ances_id.to_i
    end
    table_name_ci_type_mapper
  end
end
