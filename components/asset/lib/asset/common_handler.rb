module Asset::CommonHandler


 def get_field_value(field, error_refresh = false)
    unless @config_item
      return (field.health_field? ? Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS[:operational] : nil)
    end
    if(field.field_type == "nested_field")
      field_value = {:category_val => gracefully_get_field_value(field.name, error_refresh) }
      if field_value[:category_val].nil?
        field_value[:subcategory_val], field_value[:item_val] = nil, nil
      else
        field.nested_levels.each do |nf|
          field_value[(nf[:level] == 2) ? :subcategory_val : :item_val] = gracefully_get_field_value(nf[:name], error_refresh) unless nf[:deleted]
        end
      end
    else
      field_value = gracefully_get_field_value(field.name, error_refresh)
    end
    error_refresh ? sanitize_value_data_type(field, field_value) : field_value
  end

  def gracefully_get_field_value(field_name, error_refresh)
    if error_refresh 
      @config_item.level_field_attributes && @config_item.level_field_attributes[field_name]
    else
      begin @config_item.send(field_name) rescue nil end
    end
  end

  def sanitize_value_data_type(field, value)
    case field.dom_type
      when "checkbox"
        value = (value == "1" ? true : false)
      when "number"
        value = value.to_f
      when "integer", "bigint"
        value = value.to_i
      when "date"
        date_value = @config_item.level_field_attributes["#{field.name}_date"]
        time_value = @config_item.level_field_attributes["#{field.name}_time"]
        return Time.zone.parse(@config_item.level_field_attributes[field.name]) if !@config_item.level_field_attributes[field.name].nil? && date_value.nil? && time_value.nil?
        value = DateTime.strptime("#{date_value} #{time_value}", current_account.date_type(:short_account_date_with_time)) if date_value.present? && time_value.present?
    end
    value
  end

end
