# frozen_string_literal: true

#  DropdownValueResolver#resolve_value will take a string or an array of string which are dropdown UI values and return their IDs
#  If the given value or any one of the values is invalid it will return nil. This method handles only dropdowns and dependent dropdowns

class Itil::BusinessObject::DropdownValueResolver
  include Itil::BusinessObject::Helpers

  attr_reader :errors

  TYPE_TO_METHOD = {
    'AUTO_COMPLETE' =>  'get_dd_value_id',
    'DROPDOWN' => 'get_dd_value_id',
    'SECTION'       =>  'get_dep_dd_value_id'
  }

  def initialize(lego_entity)
    @lego_entity = lego_entity
    @ci_ids = bo_catalog_item_ids(lego_entity.fields)
    @dep_hash_cache_store = {}
    @dropdown_hash_cache_store = {}
  end

  def resolve_value(field, value, **options)
    init_errors
    if value.is_a?(Array)
      mapped_ids = value.map do |i|
        safe_send(TYPE_TO_METHOD[field.type], field, i, options)
      end
      mapped_ids.flatten!
      mapped_ids.include?(nil) ? nil : mapped_ids
    else
      safe_send(TYPE_TO_METHOD[field.type], field, value, options)
    end
  end

  def get_dd_value_id(field, value, options = {})
    value_key, id_key = get_dropdown_keys(field)

    key, inverse_key = options[:inverse].present? ? [id_key, value_key] : [value_key, id_key]

    dh = dropdown_hash_cache(field)

    if dh.blank?
      set_error({name: field.name, message: I18n.t('validation.source_field_error')}) and return
    end

    selected_values = dh.select { |item| values_equal?(item[key], value) }

    if selected_values.empty?
      set_error({name: field.name, message: I18n.t('validation.invalid_dropdown')}) and return
    end

    selected_values.first[field.type.eql?('DROPDOWN') ? key : inverse_key].to_s
  end

  #  :get_dep_dd_value_id will create a map of dropdown level to the list of possible options in that level and use this to
  #  return the ids of the given value. level should be specified as part of options and is mandatory. else nil is returned

  # rubocop:disable Metrics/PerceivedComplexity, Metrics/CyclomaticComplexity, Metrics/AbcSize
  def get_dep_dd_value_id(field, value, options = {})
    id_key = (service_item_dropdown?(field) ? :id : :display_id)
    nested_field_values = dep_hash_cache(field)

    key, inverse_key = options[:inverse].present? ? [:value, id_key] : [id_key, :value]

    if nested_field_values.blank?
      set_error({name: "#{field.name}_dd#{options[:level]}", message: I18n.t('validation.source_field_error')}) and return false
    end

    id_value_map = {}
    populate_dep_dd_dict(id_value_map, 1, nested_field_values, key, inverse_key)

    selected_values = id_value_map[options[:level]].select { |item| values_equal?(item[inverse_key], value) }

    if selected_values.empty?
      set_error({name: "#{field.name}_dd#{options[:level]}", message: I18n.t('validation.invalid_dropdown')}) and return
    end

    options[:inverse].present? ? selected_values.first[key].to_s : selected_values.map { |sv| sv[key].to_s }
  end

  def valid_dep_dd?(field, id_values_hash)
    return id_values_hash if id_values_hash.values.compact.empty? # all values are nil

    init_errors

    ivh_cpy = id_values_hash.dup
    id_key = (service_item_dropdown?(field) ? :id : :display_id)
    nested_field_values = dep_hash_cache(field)

    unless nested_field_values.present?
      set_error({name: field.name, message: I18n.t('validation.source_field_error')}) and return false
    end

    field.fields.each do |sec_field|
      ids = id_values_hash[sec_field.name]
      ivh_cpy.delete(sec_field.name)

      unless ivh_cpy.values.compact.empty? || ids # value cannot be nil, for eg. when level 1 value is nil but level 2 value exists
        set_error({name: sec_field.name, message: I18n.t('validation.conditional_not_blank')}) and return false
      end

      next unless ids

      unless nested_field_values.present? # value is not expected, for eg. when there are only 2 levels
        set_error({name: sec_field.name, message: I18n.t('validation.should_be_blank')}) and return false
      end

      selected_value = get_matching_option(nested_field_values, ids, id_key)

      unless selected_value # invalid dropdown value
        set_error({name: sec_field.name, message: I18n.t('validation.invalid_dropdown')}) and return false
      end

      id_values_hash[sec_field.name] = selected_value[id_key].to_s
      nested_field_values = selected_value[:nested_options]
    end

    id_values_hash
  end
  # rubocop:enable Metrics/PerceivedComplexity, Metrics/CyclomaticComplexity, Metrics/AbcSize

  def valid_lookup?(field, value)
    init_errors
    @lookup_field = field
    return false if invalid_input_type?(value, field)
    identifier = value.is_a?(Hash) ? value['id'].to_i : value.to_i
    res = safe_send("valid_#{LOOKUP_NAME_BY_ID[field.field_options['source_id'].to_i]}?", identifier)
    set_error({ name: field.name, message: I18n.t('validation.invalid_lookup') }) and return false unless res
    convert_to_lego_display_id(field, identifier)
  end

  private

  def invalid_input_type?(value, field)
    begin
      value.is_a?(Hash) ? value['id'].to_i : value.to_i
    rescue => _e
      set_error({ name: field.name, message: I18n.t('validation.invalid_lookup') })
      Rails.logger.error("custom object field invalid_input. account_id: #{Account.current.id} value: #{value.inspect}")
      return true
    end
    false
  end

  def convert_to_lego_display_id(field, identifier)
    return identifier.to_s unless Account.current.co_lookup_field_type?
    field.field_options['source_id'].eql?(LOOKUP_ID_BY_NAME[:custom_object].to_s) ? load_record_by_display_id(field.related_entity_id, identifier)&.id : identifier
  end

  def get_dropdown_keys(field)
    value_key, id_key = :value, :id
    is_custom_dropdown = custom_dropdown_field?(field)
    if requester_dropdown?(field)
      value_key, id_key = (is_custom_dropdown ? [:value, :display_id] : [:name, :value])
    elsif is_custom_dropdown && tpcr_dropdown?(field)
      id_key = :display_id
    end
    [value_key, id_key]
  end

  def populate_dep_dd_dict(map, level, root_list, key, inverse_key)
    root_list.each do |item|
      map[level.to_s] = (map[level.to_s] || []).concat([{key => item[key], inverse_key => item[inverse_key]}])
      populate_dep_dd_dict(map, level + 1, item[:nested_options], key, inverse_key) if item[:nested_options].present?
    end
  end

  def get_matching_option(list, ids, id_key)
    ids_list = ids.is_a?(Array) ? ids : [ids]
    return list.select { |i| i[id_key].to_s.eql?(ids_list.first) }.first if ids_list.length == 1
    return list.select { |i| ids_list.include?(i[id_key].to_s) }.first
  end

  def valid_asset?(id)
    Account.current.config_items.active.where(id: id).count.eql?(1)
  end

  def valid_requester?(id)
    Account.current.users.where(id: id).count.eql?(1)
  end

  def valid_agent?(id)
    Account.current.technicians.where(id: id).count.eql?(1)
  end

  def valid_department?(id)
    Account.current.departments.where(id: id).count.eql?(1)
  end

  def valid_group?(id)
    Account.current.groups.where(id: id).count.eql?(1)
  end

  def valid_location?(id)
    Account.current.cmdb_locations.where(id: id).count.eql?(1)
  end

  def valid_cab?(id)
    Account.current.cabs.where(id: id).count.eql?(1)
  end

  def valid_service_item?(id)
    Account.current.catalog_items.where(id: id).count.eql?(1)
  end

  def valid_custom_object?(bo_display_id)
    return false unless @lookup_field.present?
    entity = load_bo(@lookup_field.field_options['custom_object_id'])
    return false unless entity.present?
    records = fetch_lego_records_by_cond(entity.id, { bo_display_id: bo_display_id })
    records ? records.data.length.eql?(1) : false
  end

  def values_equal?(expected, actual)
    expected.to_s&.squeeze(' ')&.casecmp?(actual.to_s)
  end

  def dep_hash_cache(field)
    @dep_hash_cache_store[field.name] ||= construct_dependent_field_hash(field, @ci_ids)
  end

  def dropdown_hash_cache(field)
    @dropdown_hash_cache_store[field.name] ||= construct_dropdown_hash(field, @ci_ids)
  end

  def init_errors
    @errors = {errors: []}
  end

  def set_error(data)
    @errors[:errors] << data
  end
end
