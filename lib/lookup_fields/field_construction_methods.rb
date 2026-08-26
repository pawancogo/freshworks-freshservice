# frozen_string_literal: true
module LookupFields::FieldConstructionMethods
  include LookupFields::Constants

  SUPPORTED_OPERATORS = %w(is is_not includes_any does_not_include)

  # Validates datasources and conditions for item create and update
  def validate_lookup_field_creation(param_obj, item = nil)
    item_datasource = item_field_datasources(item) if item
    param_obj[:fields].each do |field|
      if Catalog::ItemFormField.lookup_field_check(field[:type])
        sanitize_reference_conditions_for(field)
        conditions = parse_conditions(field[:field_options][:conditions])
        # Tries to resolve the ID from DATA_SOURCES_TOKEN_BY_KEY
        # If not found, tries ITAM_DATA_SOURCES_TOKEN_BY_KEY
        # If still not found, falls back to the raw value
        datasource = DATA_SOURCES_TOKEN_BY_KEY[field[:field_options][:data_source].to_i] || (Account.current.itam_powered_from_device42? && ITAM_DATA_SOURCES_TOKEN_BY_KEY[field[:field_options][:data_source].to_i]) || field[:field_options][:data_source]

        if ParamsHelper.hash_like?(conditions)
          conditions.each do |_k, user_conditions|
            user_conditions.each do |cond|
              return false unless condition_whitelist(cond, datasource)
            end
          end
        else
          conditions.each do |cond|
            return false unless condition_whitelist(cond, datasource)
          end
        end
        if field[:action].eql?('edit')
          return false unless item_datasource[field[:id]].eql?(field[:field_options][:data_source])
        end
      elsif field[:fields].present? && field[:field_options][:isSection] == 'true'
        field[:fields].each { |sec_field| sanitize_reference_conditions_for(sec_field) }
      end
    end
    true
  end

  # Construct the Meta table for look up fields having a mapping of column name of a field to its data source
  # For now, using a table named LookupFieldMapping in database.
  def modify_look_up_field_mapping(item, module_id)
    item.lookup_fields.each do |field|
      handle_field_mappings(field,item,module_id)
    end
  end

  def handle_field_mappings(field, item, module_id)
    build_and_save(field, item, module_id)
  end

  def build_and_save (field, item, module_id)
    return if has_lookup_mapping?(item,field,module_id)
    look_up_field_mapping = LookupFieldMapping.new  
    look_up_field_mapping.data_source = field.bo_lookup? ? 0 : field.data_source
    look_up_field_mapping.bo_id = field.bo_id.to_i if field.bo_lookup?
    look_up_field_mapping.item_id = item.id
    look_up_field_mapping.column_id = field.column_name.split('_').last
    look_up_field_mapping.data_type = LOOKUP_DATA_TYPES[field.column_name.split('_')[1].to_sym]
    look_up_field_mapping.module_id = module_id
    look_up_field_mapping.save!
  end

  def decorate_lookup_field(field)
    return unless Catalog::ItemFormField.lookup_field_check(field['type'])
    add_lookup_link(field)
    remove_choices_key(field)
    serialize_conditions(field)
  end

  def add_lookup_link(field)
    if LookupFields::Constants::ITAM_LINK_BY_DATA_SOURCE_ID.key?(field['field_options']['data_source'].to_s)
      field['field_options']['link'] = LookupFields::Constants::ITAM_LINK_BY_DATA_SOURCE_ID[field['field_options']['data_source'].to_s]
    else
      field['field_options']['link'] = LOOKUP_LINK
    end
  end

  def remove_choices_key(field)
    field.delete("choices")
  end

  def serialize_conditions(field)
    conditions = field.dig('field_options', 'conditions')
    field['field_options']['conditions'] = (conditions.instance_of?(Array) || conditions.is_a?(Hash)) ? conditions.to_json : [].to_json
  end

  private

  # TODO: To be optimized to avoid N queries to check lookup_field_mapping
  def has_lookup_mapping?(item,field,module_id)
    column_id = field.column_name.split('_').last
    lookup_mapping =  LookupFieldMapping.where(column_id: column_id,item_id: item,module_id: module_id)
    return lookup_mapping.any?
  end

  # item_datasource example: { "2af96eec-c34d-4177-80e5-71ae4f4d8159" => "1", "2dbbb798-64bd-4712-aff1-998c6b38c970" => "3" }
  def item_field_datasources(item)
    item_datasource = {}
    item.all_lookup_fields.each do |lookup_field|
      item_datasource[lookup_field.id] = lookup_field.field_options[:data_source]
    end
    item_datasource
  end

  def condition_whitelist(cond, datasource)
    filters = DATA_SOURCE_FILTERS[datasource] ||
      (Account.current.itam_powered_from_device42? ? ITAM_DATA_SOURCE_FILTERS[datasource] : nil)
    return false if filters&.exclude?(cond['name'].to_sym) || SUPPORTED_OPERATORS.exclude?(cond['operator'])
    if cond['value'].is_a?(Array)
      cond['value'] = cond['value'].map(&:to_i)
    elsif cond['value'].is_a?(String)
      cond['value'] = cond['value'].to_i
    end
    true
  end

  def sanitize_reference_conditions_for(field)
    return unless Catalog::ItemFormField.lookup_field_check(field[:type])
    return if field[:reference].blank?
    sanitize_reference_conditions(field)
  end

  def sanitize_reference_conditions(field)
    ref_field_options = field.dig('reference', 'field_options')
    return if ref_field_options.blank?

    conditions = ref_field_options['conditions']
    return if conditions.nil? || conditions.is_a?(String)

    ref_field_options['conditions'] = conditions.to_json
  end
end
