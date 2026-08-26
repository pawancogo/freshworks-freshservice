# frozen_string_literal: true

module Itil::BusinessObject::Helpers
  include Itil::BusinessObject::LegoUtil
  include Lego::Constants
  include Itil::BusinessObject::Lookup
  include LookupFields::Constants

  DEFAULT_TICKET_TYPE = "default_ticket_type"
  CUSTOM_DROPDOWN = "custom_dropdown"
  NATIVE_ITAM_READER_SOURCES = %w(assets)
  ADVANCED_ITAM_READER_SOURCES = %w(inventory_assets inventory_devices inventory_resources)

  # next_page_link will be encoded by encodeURIComponent from ui
  def fetch_lego_records(lego_entity_id, next_page_link = nil, lego_entity = nil, filter = {}, public_api = false)
    next_page_link = URI::DEFAULT_PARSER.unescape(next_page_link) unless next_page_link.nil?
    lego_entity ||= load_entity(lego_entity_id)
    entity_records = fetch_paginated_lego_records(lego_entity_id, next_page_link, filter.merge({ bo_public_api: public_api}))
    return entity_records if !entity_records || !entity_records.is_a?(LegoRecords)
    records_json = append_label_for_auto_complete(lego_entity, entity_records, public_api)
    records_json[:next_page_link] = entity_records.links['next']['href'] if entity_records.links.present? && entity_records.links.dig('next', 'href').present?
    records_json[:total_records] = fetch_lego_records_count(lego_entity_id)
    records_json
  end

  # rubocop:disable Metrics/MethodLength, Metrics/AbcSize, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity
  def append_label_for_auto_complete(lego_entity, entity_records, public_api = false)
    autocomplete_field_name_hash = {}
    business_object_lookup = {}
    business_object_lookup[:field_name] = {}
    lego_display_id_hash = Hash.new { |h, k| h[k] = Hash.new(&h.default_proc) }
    new_lookup_type = false
    lego_entity.fields.each do |field|
      if (visible_field?(field) && (autocomplete_field?(field) || relationship_field?(field)) && !field.field_options['source_id'].to_i.eql?(LOOKUP_ID_BY_NAME[:location])) ||
          (public_api && visible_lookup_field?(field) && (autocomplete_field?(field) || relationship_field?(field)))
        autocomplete_field_name_hash[field.name] = field.field_options['source_id'].to_i
        business_object_lookup[:field_name][field.name] = field.field_options['custom_object_id'] if field.field_options['source_id'].to_i.eql?(LOOKUP_ID_BY_NAME[:custom_object])
        new_lookup_type = field.type.eql?(FIELD_TYPES[:relationship]) || new_lookup_type
      end
    end
    autocomplete_field_details = {}
    LOOKUP_SOURCE.each do |lookup_field|
      autocomplete_field_details[lookup_field[:id]] = { ids:[], id_vals: {} }
    end
    all_records = []
    entity_records.data.each do |record|
      temp_record = {}
      temp_record[:id] = record.id
      temp_record[:version] = record.version
      temp_record[:data] = record.data
      all_records.push(temp_record)
      autocomplete_field_name_hash.each do |field_name, field_source_id|
        tmp_id = temp_record[:data][field_name.to_sym]
        if tmp_id.present? && field_source_id.eql?(LOOKUP_ID_BY_NAME[:custom_object])
          bo_id = business_object_lookup[:field_name][field_name]
          business_object_lookup[:rec_ids] ||= {}
          business_object_lookup[:rec_ids][bo_id] ||= []
          business_object_lookup[:rec_ids][bo_id] << tmp_id
        else
          autocomplete_field_details[field_source_id][:ids].push(tmp_id.to_i)
        end
      end
    end
    autocomplete_field_details.each do |source_id, data|
      if source_id.eql?(LOOKUP_ID_BY_NAME[:custom_object])
        data[:id_vals] = list_of_custom_object(business_object_lookup, lego_display_id_hash, new_lookup_type)
      else
        data[:id_vals] = safe_send("list_of_#{LOOKUP_NAME_BY_ID[source_id]}", data[:ids]) if data[:ids].count > 0
      end
    end
    all_records.each do |record|
      autocomplete_field_name_hash.each do |field_name, field_source_id|
        data_id = record[:data][field_name.to_sym].to_i if record[:data][field_name.to_sym].present?
        data_id = lego_display_id_hash[field_name.to_sym][record[:data][field_name.to_sym]] if Account.current.co_lookup_field_type? && field_source_id.eql?(LOOKUP_ID_BY_NAME[:custom_object])
        if data_id && ((autocomplete_field_details.dig(field_source_id, :id_vals, data_id).present?) || (field_source_id.eql?(LOOKUP_ID_BY_NAME[:custom_object]) && autocomplete_field_details.dig(field_source_id, :id_vals, field_name.to_sym, data_id).present?))
          if field_source_id.eql?(LOOKUP_ID_BY_NAME[:custom_object])
            data_name = autocomplete_field_details.dig(field_source_id, :id_vals, field_name.to_sym, data_id)
          else
            data_name = autocomplete_field_details[field_source_id][:id_vals][data_id][:value]
          end
          temp_data = { id: data_id, value: data_name }
          temp_data[:id] = record[:data][field_name.to_sym] if Account.current.co_lookup_field_type? && field_source_id.eql?(LOOKUP_ID_BY_NAME[:custom_object]) && !public_api
          temp_data.merge!(email: autocomplete_field_details[field_source_id][:id_vals][data_id][:email]) if autocomplete_field_details.dig(field_source_id, :id_vals, data_id, :email)
          record[:data][field_name.to_sym] = temp_data
        else
          temp_data = { id: data_id }
          record[:data][field_name.to_sym] = temp_data
        end
      end
    end
    { 'records': all_records }
  end
  # rubocop:enable Metrics/MethodLength, Metrics/AbcSize, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity

  # autocomplete_field_name_hash, autocomplete_field_details

  def field_hash(bo_id)
    fields = {}
    field_hash = {}
    business_object = Account.current.business_objects.find_by(id: bo_id)
    return fields, field_hash, nil  unless business_object.present?
    lego_entity = load_entity(business_object.lego_entity_id)
    return fields, field_hash, nil  unless lego_entity.present?
    lego_entity.fields.each do |field|
      next if field.deleted
      field_type = lego_field_type(field)
      source_id = field.field_options['source_id'].to_i
      field_id = field.field_options['field_id']
      catalog_item_id = field.field_options['catalog_item_id'].to_i if source_id == DD_SOURCE_ID_BY_NAME[:service_item]
      field_id = field_id.to_i unless [DD_SOURCE_ID_BY_NAME[:service_item], DD_SOURCE_ID_BY_NAME[:service_catalog_shared_fields]].include?(source_id)
      field_hash[field.name] = field_type
      fields = collect_fields(fields, field, field_type, source_id, field_id, catalog_item_id)
      fields, field_hash = nested_field_hash(field, fields, field_hash, field_type, source_id, field_id, catalog_item_id) if field_type == FIELD_OPTIONS_FIELD_TYPE[:dependent_dd] || field_type == FIELD_OPTIONS_FIELD_TYPE[:category_dep_dd]
    end
    return fields, field_hash, business_object.lego_entity_id, lego_entity
  end

  def asset_field_hash
    field_hash = {}
    list_asset_fields.each do |field|
      field_type = (field[:field_options].present? ? field[:field_options][:field_type].to_i : field[:type])
      field_hash[field[:name].to_s] = field_type
    end
    field_hash
  end

  def inventory_assets_field_hash
    extract_data_for_fields_hash(Va::Reader::ItamReaderFieldsProvider.call('asset'))
  end

  def inventory_devices_field_hash
    extract_data_for_fields_hash(Va::Reader::ItamReaderFieldsProvider.call('device'))
  end

  def inventory_resources_field_hash
    extract_data_for_fields_hash(Va::Reader::ItamReaderFieldsProvider.call('resource'))
  end

  def extract_data_for_fields_hash(fields)
    field_hash = {}
    fields.each do |field|
      field_type = (field[:field_options].present? ? field[:field_options][:field_type].to_i : field[:type])
      field_hash[field[:name].to_s] = field_type
    end
    field_hash
  end

  def catalog_field(catalog_item_id, field_id)
    field = nil
    service_item = Account.current.catalog_items.find(catalog_item_id)
    service_item.fs_visible_fields.each do |x|
      return x if x.id == field_id
      field =  section_field(x, field_id)
      break if field.present?
    end
    field
  end

  def filter_nested_query(condition, nested_fields, query, sub_level_nil_check = true)
    level = 1
    child_level = 0
    nested_fields.each do |nested_field|
      next unless should_process_nested_field?(condition, child_level, level, sub_level_nil_check)
      value = nested_field_value(condition, child_level, level)
      query[nested_field] = value
      child_level += 1 unless level == 1
      level += 1
    end
    query
  end

  def contact_display_id(custom_drop_val, field_name)
    field = Account.current.contact_form.safe_send(:contact_fields_from_cache).detect { |x| x.name == field_name }
    return unless field
    value_hash = field.safe_send(:contact_choices_from_cache).detect { |x| x[:contact_field_id] == field.id && x[:value].to_s == custom_drop_val.to_s }
    value_hash.present? ? value_hash.dig(:display_id) : value_hash
  end

  def transform_filter_params(lego_entity, filter_params)
    native_lookup_options, co_lookup_options = entity_field_options(lego_entity)
    filter_params.each do |f_name, f_value|
      if co_lookup_options.key?(f_name)
        lookup_records = fetch_multiple_lego_records(co_lookup_options[f_name], f_value)
        filter_params[f_name] = lookup_records.data.map { |rec| rec.id } if lookup_records.is_a?(LegoRecords) && lookup_records.data.present?
      elsif native_lookup_options.key?(f_name)
        filter_params[f_name] = f_value.is_a?(Array) ? f_value.map(&:to_i) : f_value.to_i
      end
    end
  end

  private

  def section_field(field, field_id)
    field.sec_fields.detect { |x| x.id == field_id } if field.sec_fields
  end

  def autocomplete_field?(field)
    field.type.eql?(FIELD_TYPES[:auto_complete]) && field.field_options['field_type'].to_i.eql?(FIELD_OPTIONS_FIELD_TYPE[:auto_complete])
  end

  def relationship_field?(field)
    field.type.eql?(FIELD_TYPES[:relationship])
  end

  def co_relationship_field?(field)
    relationship_field?(field) && field.field_options.key?('custom_object_id')
  end

  def visible_lookup_field?(field)
    META_LOOKUP_FIELDS.include?(field.name) || field.visible
  end

  def dropdown_field?(field)
    (field.type.eql?(FIELD_TYPES[:auto_complete]) || field.type.eql?(FIELD_TYPES[:dropdown])) && field.field_options['field_type'].to_i.eql?(FIELD_OPTIONS_FIELD_TYPE[:drop_down])
  end

  def dd_field?(field)
    field.type.eql?(FIELD_TYPES[:section]) && [FIELD_OPTIONS_FIELD_TYPE[:dependent_dd], FIELD_OPTIONS_FIELD_TYPE[:category_dep_dd]].include?(field.field_options['field_type'].to_i)
  end

  def visible_field?(field)
    field.deleted.eql?(false) && field.visible.eql?(true)
  end

  def lego_field_type(field)
    field.field_options.dig('field_type').present? ? field.field_options['field_type'].to_i : field.type
  end

  def nested_field_hash(field, fields, field_hash, field_type, source_id, field_id, catalog_item_id = nil)
    nested_field_name = field.fields.collect { |x| x.name }
    field_hash[field.name] = nested_field_name
    if catalog_item_id.present?
      fields[field_type][source_id][catalog_item_id][field_id] << nested_field_name
    end
    return fields, field_hash
  end

  # Accepts a single record or an array of records. Returns processed hash or array of hashes.
  def field_value(lego_record, lego_entity, field_hash = {})
    if lego_record.is_a?(Array)
      lego_record.map { |rec| field_value(rec, lego_entity, field_hash) }
    else
      handle_text_field(@lego_field_hash[FIELD_TYPES[:text]], lego_record)
      handle_text_field(@lego_field_hash[FIELD_TYPES[:paragraph]], lego_record)
      handle_time_field(@lego_field_hash[FIELD_TYPES[:date]], lego_record, :short_day_separated)
      handle_time_field(@lego_field_hash[FIELD_TYPES[:date_time]], lego_record, :short_day_with_time)
      handle_auto_field(@lego_field_hash[FIELD_OPTIONS_FIELD_TYPE[:auto_complete]], lego_record, lego_entity)
      handle_dropdown_field(@lego_field_hash[FIELD_OPTIONS_FIELD_TYPE[:drop_down]], lego_record, lego_entity)
      handle_dd_field(@lego_field_hash[FIELD_OPTIONS_FIELD_TYPE[:dependent_dd]], lego_record, field_hash)
      handle_dd_field(@lego_field_hash[FIELD_OPTIONS_FIELD_TYPE[:category_dep_dd]], lego_record, field_hash)
      lego_record[:bo_data_source] = Itil::BusinessObject.find_by(account_id: Account.current.id, lego_entity_id: lego_entity.id)&.id
      lego_record[:bo_data_source_type] = Itil::BusinessObject::BoConstants::LOOKUP_ID_BY_NAME[:custom_object]
      lego_record
    end
  end
  alias_method :bo_field_value, :field_value

  def handle_text_field(fields, lego_record)
    fields.each do |field|
      new_field = custom_field_name(field)
      lego_record[new_field] = lego_record[field.to_sym]
    end
    lego_record
  end

  def handle_time_field(fields, lego_record, time_format)
    fields.each do |field|
      time_value = lego_record[field.to_sym]
      if field.eql?('bo_created_at') || field.eql?('bo_updated_at')
        add_date_fields_iso(lego_record, time_value, field.to_sym)
        lego_record[field.to_sym] = Time.zone.parse(time_value).strftime(Account.current.date_type(:short_day_with_time_and_zone))
      else
        add_date_fields_iso(lego_record, time_value, field.to_sym)
        user_time_value = Time.zone.parse(lego_record[field.to_sym]).strftime(Account.current.date_type(time_format)) if lego_record[field.to_sym].present?
        lego_record[field.to_sym] = user_time_value
        lego_record[custom_field_name(field)] = user_time_value
      end
    end
    lego_record
  end

  def add_date_fields_iso(lego_record, field_value, field)
    lego_record["#{field}_iso"] = field_value
  end

  # rubocop:disable Metrics/AbcSize
  def handle_auto_field(fields, lego_record, lego_entity)
    fields.each do |source_id, fields|
      include_email = true if source_id == LOOKUP_ID_BY_NAME[:requester] || source_id == LOOKUP_ID_BY_NAME[:agent]
      if source_id == LOOKUP_ID_BY_NAME[:custom_object]
        new_fields = {}
        new_lookup_type = false
        custom_object_lookup = {field_name:{} , rec_ids:{} }

        fields.each do |field_name|
          selected_field = lego_entity.fields.detect { |entity_field| field_name.eql?(entity_field.name) }
          next unless selected_field.visible && lego_record[field_name.to_sym].present?
          new_lookup_type = new_lookup_type || selected_field.type.eql?(FIELD_TYPES[:relationship])
          target_co_id = selected_field.field_options['custom_object_id']
          custom_object_lookup[:field_name][field_name] = target_co_id
          new_fields[:"#{field_name}_data_source"] = target_co_id
          custom_object_lookup[:rec_ids][target_co_id] ||= []
          custom_object_lookup[:rec_ids][target_co_id] << lego_record[field_name.to_sym]
        end
        lego_display_id_hash = Hash.new { |h, k| h[k] = Hash.new(&h.default_proc) }
        response_data = list_of_custom_object(custom_object_lookup, lego_display_id_hash, new_lookup_type)
        if Account.current.co_lookup_filtering?
          response_data.deep_stringify_keys.each do |key, value|
            if Account.current.co_lookup_field_type?
              mapping = lego_display_id_hash[key.to_sym]
              lego_record_val = mapping[lego_record[key.to_sym]]
            else
              lego_record_val = lego_record[key.to_sym]
            end
            new_fields[:"#{key}_value"] = value[lego_record_val.to_s]
            new_fields[:"#{key}_data_source_type"] = source_id
          end
        else
          response_data.each do |response_key , response_val|
            new_fields[:"#{response_key}_value"] = response_val.values.first
            new_fields[:"#{response_key}_data_source_type"] = source_id
          end
        end
        lego_display_id_hash.each { |response_key , response_val| lego_record[response_key] = response_val[lego_record[response_key]] if response_val.key?(lego_record[response_key]) }
      else
        ids, new_fields = collect_field_value(fields, lego_record, include_email, source_id)
        new_fields = auto_complete_value(ids, source_id, new_fields)
      end

      lego_record.merge!(new_fields)
    end
    lego_record
  end
  # rubocop:enable Metrics/AbcSize

  def handle_dropdown_field(fields, lego_record, lego_entity)
    modify_dropdown_values(lego_record, lego_entity)
    fields.each do |source_id, field_hash|
      catalog_item_id, field_hash = modify_field_hash(source_id, field_hash) if source_id == DD_SOURCE_ID_BY_NAME[:service_item]
      field_hash.each_with_index do |record, index|
        if record.is_a?(Hash)
          record.each do |field_id, field_names|
            _ids, new_fields = collect_field_value(field_names, lego_record)
            new_fields = dropdown_value(field_id, source_id, new_fields, catalog_item_id[index] || nil)
            lego_record.merge!(new_fields) if new_fields.present?
          end
        else
          _ids, new_fields = collect_field_value(record[1], lego_record)
          new_fields = dropdown_value(record[0], source_id, new_fields, catalog_item_id || nil)
          lego_record.merge!(new_fields) if new_fields.present?
        end
      end
    end
    lego_record
  end

  def handle_dd_field(fields, lego_record, field_map = {})
    fields.each do |source_id, field_hash|
      catalog_item_id, field_hash = modify_field_hash(source_id, field_hash) if source_id == DD_SOURCE_ID_BY_NAME[:service_item]
      Array.wrap(field_hash).each_with_index do |field, index|
        field.each do |field_id, field_names|
          field_names.each do |parent_level_field|
            _ids, new_fields = collect_field_value(field_map[parent_level_field], lego_record)
            lego_record[parent_level_field] = {}
            lego_record[parent_level_field][:nested_fields] = new_fields
            new_fields = dd_value(DD_SOURCE_NAME_BY_ID[source_id], field_id, new_fields, parent_level_field, catalog_item_id.present? ? catalog_item_id[index] : nil)
            lego_record.merge!(new_fields) if new_fields.present?
          end
        end
      end
    end
    return lego_record
  end

  def modify_field_hash(source_id, field_hash)
    catalog_item_id = field_hash.keys
    val = []
    catalog_item_id.each do |item_id|
      val << field_hash[item_id]
    end
    return catalog_item_id, val
  end

  def modify_dropdown_values(lego_record, lego_entity)
    return unless Account.current.co_lookup_field_type?
    lego_entity.fields.each do |field|
      next unless field.type.eql?(FIELD_TYPES[:dropdown]) && lego_record[field.name.to_sym].present?
      drop_value = lego_record[field.name.to_sym]
      lego_record[field.name.to_sym] = enum_dropdown_values(field.field_options, drop_value, 'id')
    end
  end

  def convert_enum_params(business_object, params)
    enum_field_options = business_object.lego_fields.each_with_object({}) { |field, hsh| hsh[field.name] = field.field_options if field.type.eql?(FIELD_TYPES[:dropdown]) }
    params.each do |f_name, f_value|
      params[f_name] = enum_dropdown_values(enum_field_options[f_name], f_value, 'value') if enum_field_options.key?(f_name) && f_value.present?
    end
  end

  def convert_enum_values(business_object, record)
    enum_field_options = business_object.lego_fields.each_with_object({}) { |field, hsh| hsh[field.name] = field.field_options if field.type.eql?(FIELD_TYPES[:dropdown]) }
    record.data.each do |f_name, f_value|
      record.data[f_name] = enum_dropdown_values(enum_field_options[f_name.to_s], f_value, 'id') if enum_field_options.key?(f_name.to_s) && f_value.present?
    end
  end

  def convert_record_values(business_object, records)
    co_lookup_fields = {}
    enum_field_options = business_object.lego_fields.each_with_object({}) do |field, hsh|
      co_lookup_fields[field.name] = field.field_options if visible_field?(field) && (autocomplete_field?(field) || relationship_field?(field))
      hsh[field.name] = field.field_options if field.type.eql?(FIELD_TYPES[:dropdown])
    end
    records.each do |record|
      record[:data].each do |f_name, f_value|
        record[:data][f_name] = nil if co_lookup_fields[f_name.to_s].present? && f_value.is_a?(Hash) && f_value[:id].blank?
        record[:data][f_name] = enum_dropdown_values(enum_field_options[f_name.to_s], f_value, 'id') if enum_field_options.key?(f_name.to_s) && f_value.present?
      end
    end
  end

  def enum_dropdown_values(field_options, drop_value, id_or_value)
    source_id = field_options['source_id'].to_i
    field_id = field_options['field_id'].to_i
    case source_id
    when DD_SOURCE_ID_BY_NAME[:ticket], DD_SOURCE_ID_BY_NAME[:problem], DD_SOURCE_ID_BY_NAME[:change], DD_SOURCE_ID_BY_NAME[:release] then
      compare_value, return_value = id_or_value.eql?('id') ? [:value, :id] : [:id, :value]
      field = Account.current.global_workspace_from_cache.safe_send("#{DD_SOURCE_NAME_BY_ID[source_id]}_fields_from_cache").detect { |x| x.id == field_id }
      localized_api_choices = I18n.with_locale(I18n.default_locale) { field.api_choices }
      selected_choice = localized_api_choices.detect { |ch| ch[compare_value].to_s.eql?(drop_value.to_s) }
      Rails.logger.info("#enum_dropdown_values TCPR selected_choice - #{selected_choice.inspect}")
      selected_choice&.dig(return_value)
    when DD_SOURCE_ID_BY_NAME[:requester] then
      compare_value, return_value = id_or_value.eql?('id') ? [:name, :value] : [:value, :name]
      field = Account.current.contact_form.safe_send(:contact_fields_from_cache).detect { |x| x.id == field_id }
      selected_choice = field.choices.detect { |ch| ch[compare_value].to_s.eql?(drop_value.to_s) }
      Rails.logger.info("#enum_dropdown_values requester selected_choice - #{selected_choice.inspect}")
      selected_choice&.dig(return_value)
    end
  end

  def determine_compare_return_values(id_or_value, first_value, second_value)
    id_or_value.eql?('id') ? [first_value, second_value] : [second_value, first_value]
  end

  def determine_compare_return_values_for_field(field_type, id_or_value)
    if field_type == CUSTOM_DROPDOWN
      determine_compare_return_values(id_or_value, :value, :display_id)
    else
      determine_compare_return_values(id_or_value, :value, :id)
    end
  end

  def extract_field_from_options(field_options)
    source_id = field_options['source_id'].to_i
    field_id = field_options['field_id'].to_i
    find_tcpr_module_field(source_id, field_id)
  end

  def find_custom_dd_choice(field, drop_value, id_or_value)
    compare_value, _return_value = determine_compare_return_values_for_field(field.field_type, id_or_value)
    localized_api_choices = I18n.with_locale(I18n.default_locale) { field.api_choices }
    find_selected_choice(localized_api_choices, compare_value, drop_value)
  end

  def return_value_for_field_type(field_type, id_or_value)
    _compare_value, return_value = determine_compare_return_values_for_field(field_type, id_or_value)
    return_value
  end

  def find_tcpr_module_field(source_id, field_id)
    Account.current.safe_send("#{DD_SOURCE_NAME_BY_ID[source_id]}_fields_from_cache").detect { |x| x.id == field_id }
  end

  def find_selected_choice(choices, compare_value, drop_value)
    choices.detect { |ch| ch[compare_value].to_s.eql?(drop_value.to_s) }
  end

  def custom_dd_dropdown_values(field_options, drop_value, id_or_value)
    field = extract_field_from_options(field_options)
    return drop_value unless subflow_switched_field?(field&.field_type)
    selected_choice = find_custom_dd_choice(field, drop_value, id_or_value)
    Rails.logger.info("#enum_dropdown_values TCPR selected_choice - #{selected_choice.inspect}")
    selected_choice&.dig(return_value_for_field_type(field.field_type, id_or_value))
  end

  def subflow_switched_field?(field_type)
    [DEFAULT_TICKET_TYPE, CUSTOM_DROPDOWN].include?(field_type)
  end

  def auto_complete_value(ids, source_id, field_map)
    return ids if ids.blank?
    safe_send("list_of_#{LOOKUP_NAME_BY_ID[source_id]}", ids, field_map)
  end

  def dropdown_value(field_id, source_id, new_fields, catalog_item_id = nil)
    return field_id if field_id.blank? || field_id == 0
    case source_id
    when DD_SOURCE_ID_BY_NAME[:ticket], DD_SOURCE_ID_BY_NAME[:problem], DD_SOURCE_ID_BY_NAME[:change], DD_SOURCE_ID_BY_NAME[:release] then
      field = Account.current.safe_send("#{DD_SOURCE_NAME_BY_ID[source_id]}_fields_from_cache").detect { |x| x.id == field_id }
      tpcr_dropdown_value(field, new_fields, DD_SOURCE_NAME_BY_ID[source_id])
    when DD_SOURCE_ID_BY_NAME[:requester] then
      req_field = Account.current.contact_form.safe_send(:contact_fields_from_cache).detect { |x| x.id == field_id }
      req_field_value(req_field, new_fields)
    when DD_SOURCE_ID_BY_NAME[:service_item] then
      sr_field_value(field_id, new_fields, catalog_item_id)
    when DD_SOURCE_ID_BY_NAME[:service_catalog_shared_fields] then
      shared_field_value(field_id, new_fields)
    end
  end

  def tpcr_dropdown_value(field, new_fields, source)
    return nil unless field.present?
    return custom_dropdown_value(field, new_fields, source) unless field.is_default_field?
    new_fields.each do |field_name, item_id|
      entry = field.api_choices.detect { |x| x[:id] == item_id.to_i }
      new_fields[field_name] = (entry.present? ? entry[:value] : nil)
    end
    new_fields
  end

  def custom_dropdown_value(field, new_fields, mod_name, catalog = nil)
    return nil unless field.present?
    key = (catalog.present? ? :id : :display_id)
    new_fields.each do |field_name, item_id|
      item_id = item_id.to_i unless catalog.present?
      entry = field.safe_send("#{mod_name}_picklist_value_from_cache".to_sym).detect { |x| x[key] == item_id }
      new_fields[field_name] = (entry.present? ? entry[:value] : nil)
    end
    new_fields
  end

  def req_field_value(field, new_fields)
    return nil unless field.present?
    return custom_dropdown_value(field, new_fields, :requester) if field.field_type == :custom_dropdown
    new_fields.each do |field_name, item_id|
      entry = field.choices.detect { |x| x[:value] == item_id&.to_sym }
      new_fields[field_name] = (entry.present? ? (entry[:name].frozen? ? entry[:name].dup : entry[:name]) : nil)
    end
    new_fields
  end

  def sr_field_value(field_id, new_fields, catalog_item_id)
    field = catalog_field(catalog_item_id, field_id)
    custom_dropdown_value(field, new_fields, :catalog, true)
  end

  def shared_field_value(field_id, new_fields)
    shared_field = ServiceCatalog::ReferenceForm.find_shared_field(field_id)
    return nil unless shared_field

    new_fields.each do |field_name, item_id|
      entry = shared_field.choices.detect { |choice| choice.id == item_id }
      new_fields[field_name] = (entry.present? ? entry.value : nil)
    end
    new_fields
  end

  def collect_fields(fields, field, field_type, source_id, field_id, catalog_item_id = nil)
    if field_id.present? && field_id != 0
      fields = collect_dd_fields(fields, field, field_type, source_id, field_id, catalog_item_id)
    elsif source_id != 0 || (field_type == FIELD_OPTIONS_FIELD_TYPE[:auto_complete] && LOOKUP_NAME_BY_ID[source_id] == :asset)
      fields = collect_auto_fields(fields, field, field_type, source_id)
    else
      fields[field_type] = [] unless field_type.in?(fields)
      fields[field_type] << field.name
    end
    fields
  end

  def collect_auto_fields(fields, field, field_type, source_id)
    fields[field_type] ||= {}
    fields[field_type][source_id ] = [] unless source_id.in?(fields[field_type])
    fields[field_type][source_id] << field.name
    fields
  end

  def collect_dd_fields(fields, field, field_type, source_id, field_id = nil, catalog_item_id = nil)
    fields[field_type] ||= {}
    fields[field_type][source_id ] = {}unless source_id.in?(fields[field_type])
    if catalog_item_id.present?
      collect_dd_fields(fields[field_type], field, source_id, catalog_item_id, field_id )
    else
      fields[field_type][source_id][field_id] = [] unless field_id.in?(fields[field_type][source_id])
      fields[field_type][source_id][field_id] << field.name
    end
    fields
  end

  def collect_field_value(fields_arr, lego_record, include_email = false, source_id = false)
    ids = []
    new_fields = {}
    return ids, new_fields if fields_arr.blank?
    fields_arr.each do |field|
      field_id = lego_record[field.to_sym]
      ids << field_id
      new_field_name = custom_field_name(field)
      new_fields[new_field_name] = field_id
      new_fields["#{field}_data_source_type".to_sym] = source_id if source_id.present?
      new_fields["#{field}_email".to_sym] = field_id if include_email.present?
    end
    return ids, new_fields
  end

  def get_headers(field)
    return unless visible_field?(field)
    case field.type.to_sym
    when :TEXT, :NUMBER, :PARAGRAPH, :DATE, :DATE_TIME
      field.label
    when :AUTO_COMPLETE, :RELATIONSHIP, :DROPDOWN
      lookup_header(field)
    when :SECTION
      field.fields.map { |x|  I18n.t('admin.business_object.nested_field_label', field_name: field.label, position: x.position) }
    end
  end

  def lookup_header(field)
    header_row = []
    if autocomplete_field?(field) || relationship_field?(field)
      header_row << (user_lookup_field?(field) ? [field.label, I18n.t('admin.business_object.export.name', field_name: field.label)] : [field.label])
      header_row << [I18n.t('admin.business_object.export.lookup', field_name: field.label)] if @look_up_ids
    elsif dropdown_field?(field)
      header_row << field.label
    end
    header_row
  end

  def construct_dropdown_hash(field, catalog_item_ids = [])
    source_id = field.field_options['source_id'].to_i
    case source_id
    when DD_SOURCE_ID_BY_NAME[:requester]
      req_dropdown_field_hash(field)
    when DD_SOURCE_ID_BY_NAME[:service_item]
      service_items_dropdown_field_hash(field, catalog_item_ids)
    when DD_SOURCE_ID_BY_NAME[:service_catalog_shared_fields]
      shared_fields_dropdown_field_hash(field)
    else
      tpcr_dropdown_field_hash(field, source_id)
    end
  end

  def construct_dependent_field_hash(field, catalog_item_ids)
    source_id = field.field_options['source_id'].to_i
    case source_id
    when DD_SOURCE_ID_BY_NAME[:service_item]
      service_items_dropdown_field_hash(field, catalog_item_ids, true)
    when DD_SOURCE_ID_BY_NAME[:service_catalog_shared_fields]
      shared_fields_dropdown_field_hash(field)
    else
      tpcr_dropdown_field_hash(field, source_id, true)
    end
  end

  def req_dropdown_field_hash(field)
    req_dropdown_field = user_field(field.field_options['field_id'].to_i)
    return unless req_dropdown_field
    (req_dropdown_field.field_type == :custom_dropdown) ? custom_dropdown_hash(req_dropdown_field, :requester) : req_dropdown_field.choices
  end

  def service_items_dropdown_field_hash(field, catalog_ids = [], nested_field = false)
    @bo_service_items ||= Account.current.catalog_items.where(id: catalog_ids).each_with_object({}) { |obj, hsh| hsh[obj.id] = obj }
    item = @bo_service_items[field.field_options['catalog_item_id'].to_i]
    return unless item
    item.fs_visible_fields.each do |item_field|
      return custom_dropdown_hash(item_field, :catalog) if item_field.id == field.field_options['field_id']
      next unless item_field.has_section?
      item_field.sec_fields.each do |sec_field|
        return custom_dropdown_hash(sec_field, :catalog) if sec_field.id == field.field_options['field_id']
      end
    end
    nil
  end

  def shared_fields_dropdown_field_hash(field)
    shared_field = ServiceCatalog::ReferenceForm.find_shared_field(field.field_options['field_id'])
    return unless shared_field

    # Use build_nested_picklist via cache to get the correct structure:
    # { id: uuid, display_id: uuid, value: text, nested_options: [...] }
    # This is required for export to correctly resolve UUID-based choice values
    shared_field.service_catalog_shared_fields_picklist_value_from_cache
  end

  def tpcr_dropdown_field_hash(field, source_id, nested_field = false)
    tpcr_dropdown_field = tpcr_field(field.field_options['field_id'].to_i, source_id)
    return unless tpcr_dropdown_field
    if nested_field
      tpcr_dropdown_field.category_field? ? Account.current.shared_picklist_value_from_cache : custom_dropdown_hash(tpcr_dropdown_field, DD_SOURCE_NAME_BY_ID[source_id])
    else
      tpcr_dropdown_field.is_default_field? ? tpcr_dropdown_field.api_choices : custom_dropdown_hash(tpcr_dropdown_field, DD_SOURCE_NAME_BY_ID[source_id])
    end
  end

  def custom_dropdown_hash(field_obj, module_name)
    field_obj.safe_send("#{module_name}_picklist_value_from_cache".to_sym)
  end

  def custom_dropdown_field?(field)
    source_id = field.field_options['source_id'].to_i
    case source_id
    when DD_SOURCE_ID_BY_NAME[:requester]
      user_field(field.field_options['field_id'].to_i)&.field_type.eql?(:custom_dropdown)
    when DD_SOURCE_ID_BY_NAME[:service_item]
      true
    when DD_SOURCE_ID_BY_NAME[:service_catalog_shared_fields]
      true
    else
      !tpcr_field(field.field_options['field_id'].to_i, source_id)&.is_default_field?
    end
  end

  def user_field(field_id)
    @user_fields ||= Account.current.contact_form.safe_send(:contact_fields_from_cache).each_with_object({}) { |obj, hsh| hsh[obj.id] = obj }
    @user_fields[field_id]
  end

  def tpcr_field(field_id, source_id)
    @tpcr_fields ||= {}
    @tpcr_fields[source_id] ||= Account.current.safe_send("#{DD_SOURCE_NAME_BY_ID[source_id]}_fields_from_cache").each_with_object({}) { |obj, hsh| hsh[obj.id] = obj }
    @tpcr_fields[source_id][field_id]
  end

  def service_item_dropdown?(field)
    field.field_options['source_id'].to_i.eql?(DD_SOURCE_ID_BY_NAME[:service_item])
  end

  def requester_dropdown?(field)
    field.field_options['source_id'].to_i.eql?(DD_SOURCE_ID_BY_NAME[:requester])
  end

  def shared_fields_dropdown?(field)
    field.field_options['source_id'].to_i.eql?(DD_SOURCE_ID_BY_NAME[:service_catalog_shared_fields]) &&
      [FIELD_OPTIONS_FIELD_TYPE[:drop_down], FIELD_OPTIONS_FIELD_TYPE[:dependent_dd]].include?(field.field_options['field_type'].to_i)
  end

  def tpcr_dropdown?(field)
    DD_SOURCE_ID_BY_NAME.fetch_values(:ticket, :problem, :change, :release).include?(field.field_options['source_id'].to_i)
  end

  def unescape_html(value_array)
    value_array.map! { |val| CGI.unescapeHTML(val.to_s.squeeze(' ')) if val }
  end

  def bo_catalog_item_ids(bo_fields)
    bo_fields.map { |field| visible_field?(field) && service_item_dropdown?(field) && field.field_options['catalog_item_id'].to_i }.uniq
  end

  def user_lookup_field?(field)
    [LOOKUP_ID_BY_NAME[:requester], LOOKUP_ID_BY_NAME[:agent]].include?(field.field_options['source_id'].to_i)
  end

  def dd_value(mod, field_id, new_fields, parent_level_field, level = 0, catalog_item_id)
    key = catalog_item_id.present? ? :id : :display_id
    field = nested_field(mod, field_id, catalog_item_id)
    if field.present?
      picklist_val = ((mod != :service_item && field.respond_to?(:category_field?) && field.category_field?) ? Account.current.shared_picklist_value_from_cache : field.safe_send("#{mod}_picklist_value_from_cache"))
      new_fields.each do |field_name, item_id|
        next if item_id.blank?
        item_id = item_id.to_i unless mod == :service_item || mod == :service_catalog_shared_fields
        picklist_val = ((level == 0) ? picklist_val.detect { |x| x[key] == item_id } : nested_child_value(picklist_val, item_id, key))
        new_fields[field_name] = (picklist_val.present? ? picklist_val[:value] : nil)
        level += 1
      end
    else
      Rails.logger.info("[dd_value] Field not found (possibly deleted). mod: #{mod}, field_id: #{field_id}, catalog_item_id: #{catalog_item_id}, new_fields: #{new_fields.inspect}, account_id: #{Account.current.id}")
    end
    new_fields[custom_field_name(parent_level_field)] = new_fields.values.compact.join(',').presence
    new_fields
  end

  def nested_child_value(picklist_val, display_id, key)
    return nil if picklist_val.blank? || picklist_val[:nested_options].blank?
    picklist_val = picklist_val[:nested_options]
    picklist_val.detect { |x| x[key] == display_id }
  end

  def nested_field(mod, field_id, catalog_item_id)
    if mod == :service_item
      catalog_field(catalog_item_id, field_id)
    elsif mod == :service_catalog_shared_fields
      ServiceCatalog::ReferenceForm.find_shared_field(field_id)
    else
      Account.current.safe_send("#{mod}_fields_from_cache").detect { |x| x.id == field_id }
    end
  end

  def entity_field_options(lego_entity)
    native_lookup_options, co_lookup_options = {}, {}
    lego_entity.fields.each do |field|
      next unless relationship_field?(field)
      field.field_options.key?('lego_related_object_type') ? native_lookup_options[field.name.to_sym] = field.related_entity_id : co_lookup_options[field.name.to_sym] = field.related_entity_id
    end
    return native_lookup_options, co_lookup_options
  end

  def fetch_ws_bo(workspace)
    workspace.safe_send('ws_business_objects')
  end

  def should_process_nested_field?(condition, child_level, level, sub_level_nil_check)
    # :nocov:
    return false if level != 1 && condition[:nested_rules][child_level].blank?
    # :nocov:
    value = (level == 1) ? condition[:value] : condition[:nested_rules][child_level][:value]
    return false if sub_level_nil_check && value.blank? && level != 1
    true
  end

  def nested_field_value(condition, child_level, level)
    value = (level == 1) ? condition[:value] : condition[:nested_rules][child_level][:value]
    value.presence
  end

  def itam_reader_sources
    Account.current.itam_powered_from_device42? ? ADVANCED_ITAM_READER_SOURCES : NATIVE_ITAM_READER_SOURCES
  end

  # Helper method to get sandbox object type configurations from LOOKUP_SOURCE
  def sandbox_object_type_configurations
    @sandbox_object_type_configurations ||= Itil::BusinessObject::BoConstants::LOOKUP_SOURCE.each_with_object({}) do |source, hash|
      key = source[:name].to_s.pluralize
      hash[key] = {
        association: source[:association],
        configuration_type: source[:configuration_type]
      }
    end.freeze
  end

  # Helper method to get configuration by object type name
  def get_object_configuration(object_type)
    sandbox_object_type_configurations[object_type]
  end
end
