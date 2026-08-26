# frozen_string_literal: true

class Import::BusinessObjectImport < BaseWorker
  include Itil::BusinessObjectImportHelper

  # queue will be changed based on confirmation
  sidekiq_options queue: :configItemsImport

  DATE_TIME_REGEX = /\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$/
  DATE_REGEX = /\d{4}-\d{2}-\d{2}$/

  def perform(args)
    @import_params = args.symbolize_keys
    initialize_params
    @redis_last_updated = Time.now.to_i - 60
    import
  end

  def initialize_params
    @type = I18n.t('admin.business_object.import.type')
    @dropdown_hash = Hash.new
    @lookup_source = Hash.new
    @nested_field = Hash.new
    @lookup_values = Hash.new
    @failure_records = Hash.new
    @created_records = 0
    @updated_records = 0
  end

  def construct_hash
    read_file @import_params[:file_info]['file_location']
    fetch_lookup_values
    service_item_ids = bo_catalog_item_ids(@lego_entity.fields)
    @lego_entity.fields.each do|field|
      field_name = field.name.to_sym
      next unless visible_field?(field)
      if autocomplete_field?(field) || relationship_field?(field)
        construct_lookup_hash(field)
      elsif dropdown_field?(field)
        @dropdown_hash[field_name] = construct_dropdown_hash(field, service_item_ids) || []
        @dropdown_hash[field_name] << {custom_dropdown: custom_dropdown_field?(field)}
      elsif dd_field?(field)
        @nested_field[field_name] = construct_dependent_field_hash(field, service_item_ids) || []
      end
    end
  end

  def construct_lookup_hash(field)
    source_id = field.field_options['source_id'].to_i
    if source_id.eql?(LOOKUP_ID_BY_NAME[:custom_object])
      @lookup_source[source_id] ||= {}
      co_id = fetch_target_co_id(field)
      return if @lookup_source.dig(source_id, co_id)
      @lookup_source[source_id][co_id] = {}
      business_object_hash(source_id, field)
    else
      return if @lookup_source[source_id]
      @lookup_source[source_id] = {}
      send("#{LOOKUP_NAME_BY_ID[source_id]}_hash", source_id)
      @lookup_source[source_id].transform_keys! { |key| key.strip.downcase }
    end
  end

  # rubocop:disable AbcSize
  def import
    set_current_user
    load_business_object(@import_params[:business_object].to_i)
    current_workspace
    construct_hash
    map_records
    build_error_file if @failure_records.present?
    UserNotifier.notify_business_object_import(email_params).deliver_custom
  rescue => e
    NewRelic::Agent.notice_error(e)
    Rails.logger.error "Error in #{@type}_import for object id #{@item.id}::#{e.message}\n#{e.backtrace.join("\n")}"
    UserNotifier.notify_business_object_import(email_params(true)).deliver_custom
  ensure
    update_redis_keys(@rows.count, @created_records, @updated_records, @failure_records.keys.count)
    current_account.business_object_import.find_by(import_object: @item.id)&.destroy
    set_others_redis_expiry(@import_params[:redis_key], 180)
    cleanup_file
  end

  def map_records
    @rows.shift
    @rows.each.with_index(ROW_NUM) do |row, row_index|
      update_redis_keys(@rows.count, @created_records, @updated_records, @failure_records.keys.count) if Time.now.to_i - @redis_last_updated > 60
      @failed_record = false
      @row_index = row_index
      @lego_record = Hash.new
      assign_values(row)
      next if @failed_record
      handle_lego_record(@lego_record, row_index)
    end
  end

  def handle_lego_record(lego_record, row_index = nil)
    record_id = @lego_record[:bo_display_id]
    lego_response = (record_id ? update_lego_record(@item.lego_entity_id, nil, @lego_record) : add_lego_record(@item.lego_entity_id, @lego_record))
    if lego_response && lego_response.is_a?(Lego::LegoRecord)
      record_id ? @updated_records += 1 : @created_records += 1
    else
      error = (record_id ? 'admin.business_object.import.update_failure' : 'admin.business_object.import.create_failure')
      add_error(nil, error)
    end
  end

  def assign_values(row_values)
    record = {}
    get_file_info('fields').map { |field| record.merge!(:"#{field[0]}" => row_values[field[1].to_i]&.strip) }
    validate_field_values(record)
    @lego_record[:bo_display_id] = record[:record_id]
  end

  def validate_field_values(record)
    @lego_entity.fields.each do |lego_entity_field|
      next unless visible_field?(lego_entity_field) && field_value_present?(lego_entity_field, record)
      break if @failed_record
      case lego_entity_field.type.to_sym
      when :TEXT
        validate_text_field(lego_entity_field, @field_value)
      when :NUMBER
        validate_number_field(lego_entity_field, @field_value)
      when :PARAGRAPH
        validate_para_field(lego_entity_field, @field_value)
      when :AUTO_COMPLETE, :RELATIONSHIP, :DROPDOWN
        if autocomplete_field?(lego_entity_field) || relationship_field?(lego_entity_field)
          validate_lookup_field_value(lego_entity_field, @field_value)
        elsif dropdown_field?(lego_entity_field)
          validate_dropdown_value(lego_entity_field, @field_value)
        end
      when :SECTION
        validate_nested_field_values(lego_entity_field, record)
      when :DATE
        validate_date_field(lego_entity_field, @field_value)
      when :DATE_TIME
        validate_date_time_field(lego_entity_field, @field_value)
      end
    end
  end

  def fetch_lookup_values
    @lego_entity.fields.each do |field|
      next unless visible_field?(field) && (autocomplete_field?(field) || relationship_field?(field))
      lookup_source = field.field_options['source_id'].to_i
      if lookup_source.eql?(LOOKUP_ID_BY_NAME[:custom_object])
        business_object_id = fetch_target_co_id(field)
        @lookup_values[lookup_source] ||= {}
        @lookup_values[lookup_source][business_object_id] ||= []
        @lookup_values[lookup_source][business_object_id] << @rows.map { |row| row[get_file_info('fields')[field.name].to_i]&.strip&.downcase }.compact
      else
        @lookup_values[lookup_source] ||= []
        @lookup_values[lookup_source] << @rows.map { |row| row[get_file_info('fields')[field.name].to_i]&.strip&.downcase }.compact
      end
    end
    @lookup_values.keys.each do |source|
      if source.eql?(LOOKUP_ID_BY_NAME[:custom_object])
        @lookup_values[source].each do |bo_id, _value|
          @lookup_values[source][bo_id].flatten!
          @lookup_values[source][bo_id].uniq!
        end
      else
        @lookup_values[source].flatten!
        @lookup_values[source].uniq!
      end
    end
  end

  def validate_text_field(text_field, value)
    add_error(text_field.label, 'validation.exceeded_limit') if value.length > TEXT_FIELD_LIMIT
    @lego_record[text_field.name] = value
  end

  def validate_para_field(para_field, value)
    @lego_record[para_field.name] = value
  end

  def validate_number_field(num_field, value)
    add_error(num_field.label, 'validation.digits') unless only_numeric?(value)
    add_error(num_field.label, 'validation.exceeded_limit') if value.length > NUMBER_FIELD_LIMIT
    @lego_record[num_field.name] = value.to_i
  end

  def valid_date?(value)
    DATE_REGEX.match(value) && (Date.parse(value) rescue false)
  end

  def valid_date_time_value?(value)
    DATE_TIME_REGEX.match(value) && (Time.parse(value) rescue false)
  end

  def validate_date_field(date_field, value)
    return add_error(date_field.label, 'validation.date_for_bo_import') unless valid_date?(value)
    @lego_record[date_field.name.to_sym] = value
  end

  def validate_date_time_field(date_time_field, value)
    return add_error(date_time_field.label, 'validation.time_for_bo_import') unless valid_date_time_value?(value)
    @lego_record[date_time_field.name.to_sym] = value
  end

  def validate_lookup_field_value(lookup_field, lookup_value)
    source_id = lookup_field.field_options['source_id'].to_i
    if source_id.eql?(LOOKUP_ID_BY_NAME[:custom_object])
      business_object_id = fetch_target_co_id(lookup_field)
      lookup_id = @lookup_source.dig(source_id, business_object_id, lookup_value&.downcase)
    else
      lookup_id = @lookup_source[source_id][lookup_value&.downcase]
    end

    lookup_id ? (@lego_record[lookup_field.name] = (relationship_field?(lookup_field) ? lookup_id : lookup_id.to_s)) : add_error(lookup_field.label, 'validation.invalid_lookup')
  end

  def validate_dropdown_value(dropdown_field, dropdown_value)
    value, id = get_dropdown_key(dropdown_field)
    dropdown_value = CGI.escapeHTML(dropdown_value.to_s)
    values_mapped = @dropdown_hash[@lego_field_name].select do |x|
      x[value].present? && CGI.unescapeHTML(x[value]).squeeze(' ').casecmp?(CGI.unescapeHTML(dropdown_value).squeeze(' '))
    end
    if values_mapped.empty?
      add_error(dropdown_field.label, 'validation.invalid_dropdown')
      return
    end
    @lego_record[dropdown_field.name] = dropdown_field.type.eql?('DROPDOWN') ? values_mapped.first[value] : (values_mapped.first[id]).to_s
  end

  def get_dropdown_key(field)
    value_key, id = :value, :id
    if requester_dropdown?(field)
      value_key, id = (@dropdown_hash[field.name.to_sym].last[:custom_dropdown] ? [:value, :display_id] : [:name, :value])
    elsif tpcr_dropdown?(field) && @dropdown_hash[field.name.to_sym].last[:custom_dropdown]
      id = :display_id
    end
    [value_key, id]
  end

  def validate_nested_field_values(nested_field, record)
    key = (service_item_dropdown?(nested_field) ? :id : :display_id)
    nested_field_values = @nested_field[nested_field.name.to_sym]
    nested_field.fields.each do |sec_field|
      break if nested_field_values.nil?
      values_mapped = validate_section_field(nested_field_values, record[sec_field.name.to_sym], nested_field.label, sec_field.position)
      @lego_record[sec_field.name], nested_field_values = (values_mapped.present? ? [values_mapped.first[key].to_s, values_mapped.first[:nested_options]] : [nil, []])
    end
  end

  def validate_section_field(nested_values, value, field_label, level)
    value = CGI.escapeHTML(value.to_s)
    values_mapped = nested_values.select do |x|
      x[:value].present? && CGI.unescapeHTML(x[:value]).squeeze(' ').casecmp?(CGI.unescapeHTML(value).squeeze(' '))
    end
    if value.present? && values_mapped.empty?
      add_error(I18n.t('admin.business_object.nested_field_label', field_name: field_label, position: level), 'validation.invalid_nested_field')
    end
    values_mapped
  end

  def add_error(field_name = nil, error_msg)
    @failed_record = true
    @failure_records[@row_index] ||= []
    @failure_records[@row_index].push(field_name, I18n.t(error_msg))
  end

  def email_params(corrupted = false)
    emailer_params = {
      user: @current_user,
      account: current_account,
      type: @type,
      business_object: @item.title,
      total_count: @rows.count,
      created_count: @created_records,
      updated_count: @updated_records,
      failed_count: @failure_records.keys.count,
      import_file_name: get_file_info('file_name'),
      workspace: @item.workspace
    }
    emailer_params[:workspace] = @item.workspace.global_workspace? ? Account.current.workspaces_from_cache_by_display_ids[Workspace.primary_workspace_display_id] : @item.workspace
    if corrupted
      emailer_params.merge!(corrupted: true)
    else
      emailer_params.merge!(file_path: failed_file_path, file_name: failed_file_name )
      emailer_params.merge!(import_success: true) if @failure_records.empty?
    end
    emailer_params
  end
end
