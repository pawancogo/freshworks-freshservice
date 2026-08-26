# frozen_string_literal: true

class Sandbox::Decorator::CmdbConfigItemTemplate
  include Sandbox::Utils

  def decorate_data(data)
    @ci_table_column_mappings ||= {}
    ci_diff = data[CMDB_CONFIG_ITEM_SYMBOL]
    return data if ci_diff.blank?
    config_item_hash = get_config_items_hash(ci_diff)

    ci_diff.each do |_operation, data|
      data.each do |file_name, changes|
        config_item_id = file_name.to_s.remove('.txt')
        config_item = config_item_hash[config_item_id.to_i]
        ci_type_field_mappings = get_ci_type_table_column_mappings(config_item.ci_type)
        process_config_item_hash(changes, ci_type_field_mappings)
        changes[:display_id] = config_item.display_id
        CMDB_CONFIG_DATE_COLUMN.each do |col|
          changes[col.to_sym] = parse_date_time_column(changes[col.to_sym])
        end
      end
    end
  end

  private

  def parse_date_time_column(value)
    if value.kind_of?(Array)
      prod_value = value[0].presence ? covert_to_user_time_zone(value[0]) : value[0]
      sand_value = value[1].presence ? covert_to_user_time_zone(value[1]) : value[1]
      [prod_value, sand_value]
    else
      value.presence ? covert_to_user_time_zone(value) : value
    end
  end

  def process_config_item_hash(changes, ci_type_field_mappings)
    changes.each do |column, values|
      if Sandbox::Constants::CMDB_LEVEL_FIELDS_MODULES.include?(column)
        mod = column
        nested_hash = values
        table_name = get_model_class(mod.to_s.classify).table_name
        nested_hash.each do |operation, data|
          if operation.eql?(:deleted)
            nested_hash.delete(operation)
          else
            transform_config_item_field_hash(data, operation, table_name, ci_type_field_mappings)
          end
        end
      end
    end
  end

  def transform_config_item_field_hash(data, operation, table_name, ci_type_field_mappings)
    data.each do |_file_name, changes|
      changes.keys.each do |column|
        changes[column] = parse_date_time_column(changes[column]) if column.to_s.in?(CMDB_FIELD_DATE_COLUMN)
        changes[column] = parse_asset_state_column(changes[column]) if asset_state_field?(table_name, column)
        column_value = operation.eql?(:added) ? [nil, changes[column]] : changes[column]
        changes[ci_type_field_mappings[table_name][column.to_s]] = column_value if (ci_type_field_mappings[table_name] || {}).key?(column.to_s)
        changes.delete(column)
      end
    end
  end

  def asset_state_field?(table_name, column_name)
    Cmdb::CiLevel_0Field.table_name.eql?(table_name) && Cmdb::CiLevel_0Field.asset_state_field.eql?(column_name.to_sym)
  end

  def parse_asset_state_column(value)
    asset_state_hash = Cmdb::CiTypeFieldValues.fetch_ci_asset_states(Account.current).to_h.invert
    if value.kind_of?(Array)
      prod_value = value[0].presence ? asset_state_hash[value[0]] : value[0]
      sand_value = value[1].presence ? asset_state_hash[value[1]] : value[1]
      [prod_value, sand_value]
    else
      value.presence ? asset_state_hash[value] : value
    end
  end

  def get_ci_type_table_column_mappings(ci_type)
    return @ci_table_column_mappings[ci_type.id] if @ci_table_column_mappings.key?(ci_type.id)

    table_column_mappings = {}
    ci_type.get_path_fields.each do |type|
      type[:ci_field].each do |field|
        table_column_mappings[field.table_name] ||= {}
        table_column_mappings[field.table_name][field.column_name] = field.label
      end
    end

    @ci_table_column_mappings[ci_type.id] = table_column_mappings
  end

  def get_config_items_hash(ci_diff)
    config_item_ids = []
    ci_diff.each do |_operation, data|
      data.each do |file_name, _changes|
        config_item_ids << file_name.to_s.remove('.txt')
      end
    end
    Cmdb::ConfigItem.where(id: config_item_ids).includes(:ci_type).index_by(&:id)
  end

  def covert_to_user_time_zone(time)
    time.in_time_zone(TimeZone.find_time_zone).strftime(Account.current.date_type(:short_day_with_long_time_separated))
  end
end
