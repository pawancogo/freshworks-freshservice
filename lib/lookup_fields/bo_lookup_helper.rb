# frozen_string_literal: true

module LookupFields::BoLookupHelper
  include LookupFields::Constants
  include Itil::BusinessObject::Helpers
  include Workflow::FunctionalNodesUtil
  include Workflow::RangeQueryHelper

  ID_FIELDS = %w(email name)
  DEFAULT_FIELDS = { 'ticket_fields' => %w(source status urgency impact priority group_id department_id responder_id) }

  def validate_bo_lookup(value, choice_ids)
    value_array = value.to_s.split(',').map(&:to_i)
    arrays_equal?(value_array, choice_ids)
  end

  def bo_lookup_values(bo_value_hash)
    result_hash = {}
    bo_value_hash.each do |bo_source, value_hash|
      value_hash.each do |field_name, field_value|
        next unless field_value
        if defined?(requestable) && requestable.respond_to?('lookup_attribute')
          lookup_data = requestable.public_send('lookup_attribute')
          lego_data = lookup_data[field_name]&.compact if lookup_data.present?
          next if lego_data.blank?
          result_hash[field_name] = lego_data
        else
          lego_entity = load_bo(bo_source)
          resolved_field_value = bo_value(bo_source, field_value, lego_entity)
          next unless resolved_field_value
          result_hash[field_name] = field_value.is_a?(Array) ? resolved_field_value : {id: field_value, value: resolved_field_value}
        end
      end
    end
    result_hash
  end

  def bo_values(bo_value_hash)
    result_hash = {}
    bo_value_hash.each do |bo_source, value_hash|
      lego_entity = load_bo(bo_source)
      value_hash.each do |field_name, field_value|
        next unless field_value
        resolved_field_value = bo_value(bo_source, field_value, lego_entity)
        next unless resolved_field_value
        result_hash[field_name] = field_value.is_a?(Array) ? resolved_field_value : {id: field_value, value: resolved_field_value}
      end
    end
    result_hash
  end

  def bo_source_values(bo_id, values)
    result_values = []
    lego_entity = load_bo(bo_id)
    return bo_value(bo_id, values, lego_entity) unless values.is_a?(Array)
    values.each do |value_id|
      next unless value_id
      record_value = bo_value(bo_id, value_id, lego_entity)
      next unless record_value
      result_values.push([value_id, record_value])
    end
    result_values
  end

  def bo_value(bo_id, value, lego_entity = nil)
    return unless value
    lego_entity ||= load_bo(bo_id)
    return if value == Va::WfAutomationDefinition::BLANK_VALUE
    condition = [{name: 'bo_display_id', value: value}]
    result_choices = custom_object({'bo_id' => bo_id}, condition, {})
    return unless result_choices.present?
    if value.is_a?(Array)
      identity_field = fetch_entity_id_field(lego_entity)
      return result_choices.each_with_object([]) do |choice, output|
        output.push({id: choice['bo_display_id'], value: choice[identity_field]})
      end
    end
    bo_identity_value(bo_id, result_choices.first, lego_entity)
  end

  def bo_identity_value(bo_id, co_hash, lego_entity = nil)
    lego_entity ||= load_bo(bo_id)
    identity_field = fetch_entity_id_field(lego_entity)
    co_hash[identity_field.to_sym] || co_hash[identity_field]
  end

  def fetch_bo_display_ids_by_values(field_options, bo_lookup_value_array)
    begin
      lego_entity = load_bo(field_options['bo_id'].to_i)
      return [] if lego_entity.blank?

      all_records = fetch_all_lego_records(lego_entity.id, bo_lookup_value_array)
      map_records_to_display_ids(all_records, field_options['bo_id'], lego_entity)
    rescue => e
      Rails.logger.info "LEGO Error for business object lookup bo_id #{field_options['bo_id']}. Message: #{e.message}, Backtrace: #{e.backtrace}"
      return []
    end
  end

  def fetch_all_lego_records(lego_entity_id, bo_lookup_value_array)
    all_records = []
    bo_lookup_value_array.each_slice(Itil::BusinessObject::BoConstants::LEGO_MAX_PAGE_SIZE) do |ids_batch|
      lego_records = fetch_multiple_lego_records(lego_entity_id, ids_batch, page_size: Itil::BusinessObject::BoConstants::LEGO_MAX_PAGE_SIZE)
      next unless lego_records.is_a?(LegoRecords)

      all_records.concat(lego_records.data)
    end

    all_records
  end

  def map_records_to_display_ids(all_records, bo_id, lego_entity)
    all_records.map { |rec| {id: rec.data[:bo_display_id], value: bo_identity_value(bo_id, rec.data, lego_entity)} }
  end

  def fetch_co_choices(field_options, field_values, condition, item_id, mod, search_term = '')
    begin
      business_object = Account.current.business_objects.find_by(id: field_options['bo_id'].to_i)
      set_form_fields(item_id, mod, business_object&.workspace_id)

      # Initialize local map to store lego_entity_data for each BO ID
      lego_entity_data_map = {}

      choices = custom_object(field_options, condition, field_values, search_term, lego_entity_data_map) || []

      # Use the cached lego_entity_data for this specific BO ID
      lego_entity_data = lego_entity_data_map[field_options['bo_id']]
      choices.map { |x| {id: x['bo_display_id'], value: bo_identity_value(field_options['bo_id'], x, lego_entity_data)} }
    rescue => e
      Rails.logger.info "LEGO Error for service item lookup id #{item_id}, #{field_options['bo_id']}. Message: #{e.message}, Backtrace: #{e.backtrace}"
      return []
    end
  end

  def set_form_fields(item_id, mod, workspace_id)
    if mod.eql?('employee_onboarding')
      @service_item = Account.current.employee_onboarding_form.actor_form(item_id.to_i) if item_id.present?
      @form_fields = @service_item&.fields
    elsif %w[ticket change].include?(mod)
      workspace = Account.current.workspaces_from_cache_by_display_ids[workspace_id]
      @form_fields = mod.eql?('ticket') ? workspace.active_ticket_fields_from_cache : workspace.safe_send("#{mod}_fields_from_cache")
    else
      @service_item = Account.current.catalog_items.find_by(id: item_id) if item_id.present?
      @form_fields = @service_item&.fs_visible_fields
    end
  end

  def custom_object(field_options, condition, field_values, search_term = '', lego_entity_data_map = {})
    @lego_field_hash, field_hash, lego_entity, @lego_entity_data = field_hash(field_options['bo_id'].to_i)
    return [] unless lego_entity.present? && @lego_entity_data.form_options.dig('fs_identity_fields').present?

    # Store the lego_entity_data in the map for this BO ID
    lego_entity_data_map[field_options['bo_id']] = @lego_entity_data

    filter = filter_query(condition, field_values, field_hash)
    change_dropdown_filter_query(condition, filter, @lego_entity_data) if Account.current.co_lookup_field_type?
    lego_record = fetch_record(lego_entity, filter, search_term, field_options['next_page_link'])
    return [] unless lego_record.present?
    record_results = []
    lego_record.each do |rec|
      record_results << bo_field_value(rec.data, @lego_entity_data, field_hash).with_indifferent_access
    end
    record_results
  end

  def filter_query(conditions, field_values, field_hash)
    query = {}
    conditions.each do |condition|
      condition.deep_symbolize_keys!
      next unless condition[:name].in?(field_hash)
      query.merge!(co_filter_query(condition, field_values, field_hash, query))
    end
    query = query.compact
    query
  end

  # rubocop:disable Metrics/AbcSize
  def co_filter_query(condition, field_values, field_hash, query)
    if condition[:value].present? && !condition[:nested_rules].present?
      query[condition[:name]] = resolved_values(condition, field_values, field_hash[condition[:name]])
    elsif condition[:nested_rules].present?
      resolve_nested_values(condition, field_values) if field_values.dig(condition[:value]).present?
      query.merge!(filter_nested_query(condition, field_hash[condition[:name]], query))
    end
    query
  end
  # rubocop:enable Metrics/AbcSize

  def resolved_values(condition, field_values, field_type)
    value = query_value(condition, field_values, field_type)
    return if value.blank?
    value.is_a?(Array) ? value.map(&:to_s) : value.to_s
  end

  def query_value(condition, field_values, field_type)
    if condition.key?(:parent_value)
      field_value = field_values[condition[:value]]
      if (condition[:parent_value] == 'item_fields' || %w[ticket_fields change_fields].include?(condition[:parent_value])) && field_value.present?
        field_value = CGI.unescape(field_value.to_s).split(',') unless field_value.is_a?(Array)
        module_field_value(condition[:value], field_value, condition, field_type)
      elsif condition[:parent_value] == 'current_user'
        user_field_value(condition[:value], field_type, condition)
      end
    elsif !condition.key?(:parent_value)
      condition[:value]
    end
  end

  def module_field_value(field_name, field_value, condition, field_type)
    field = catalog_item_field(field_name)
    module_name = field.module_name if field.respond_to?(:module_name)
    Account.current.custom_lookup_supported_for?(module_name) ? form_field_value(field, field_value, condition, field_type) : catalog_field_value(field_name, field_value, condition, field_type)
  end

  def catalog_field_value(field_name, values, condition, field_type)
    return values unless condition.key?(:field_type) && condition[:field_type].eql?('custom_dropdown') && field_type == FIELD_OPTIONS_FIELD_TYPE[:drop_down]
    field = catalog_item_field(field_name)
    id_values = []
    values.each do |value|
      id_values << field.choices&.detect { |x| x.value.eql?(value) }&.id
    end if field.present?
    id_values || values
  end

  def form_field_value(field, values, condition, field_type)
    return values if field.nil?
    field_name = form_field_name(field)
    if field_name.eql?('email')
      resolve_requester_email(values[0], field_type)
    elsif field_type.eql?(FIELD_TYPES[:text]) && !field_name.eql?('subject')
      resolve_id_values(field, values, condition)
    elsif field.field_type.eql?('custom_dropdown') && field_type == FIELD_OPTIONS_FIELD_TYPE[:drop_down]
      form_field_choices(field, values, :value_as_str)
    else
      values
    end
  end

  def resolve_requester_email(requester_email, field_type)
    requester_email = parse_email(requester_email)[:email]
    field_type.eql?(FIELD_OPTIONS_FIELD_TYPE[:auto_complete]) ? Account.current.user_emails.user_for_email(requester_email)&.id : requester_email
  end

  def resolve_id_values(field, values, condition)
    if field.is_default_field?
      resolve_default_values(form_field_name(field), values)
    elsif @module_record.present? && field.multi_select_field?
      form_field_choices(field, values, :value_as_id)
    elsif field.all_lookup_field?
      field.bo_lookup? ? resolve_bo_lookup_values(field.bo_id, values) : resolve_lookup_values(field.data_source, values)
    else
      values
    end
  end

  def resolve_default_values(field_name, field_value)
    field_name = field_name.to_sym
    field_value = field_value[0].to_i
    field_name.eql?(:department_id) ? Account.current.departments.find_by(id: field_value)&.name : default_field_value_hash[field_name][field_value]
  end

  def resolve_lookup_values(datasource, field_value)
    @lookup_values ||= LookupFields::ViewHandler.get_datasource_value(datasource, field_value).to_h
    field_value.map { |f_value| @lookup_values[f_value.to_i] }
  end

  def resolve_bo_lookup_values(bo_id, values)
    lookup_results = bo_value(bo_id, values)
    lookup_results.map { |lookup| lookup[:value] }
  end

  def form_field_choices(field, values, condition)
    values.each_with_object([]) { |value, id_values| id_values << memozied_picklist_values(field, value, condition) }
  end

  def memozied_picklist_values(field, value, condition)
    @picklist_values ||= {}
    @picklist_values[field.name] ||= begin
      field.picklist_values.map { |choice| [choice.display_id, choice.value] }.to_h
    end
    condition.eql?(:value_as_id) ? @picklist_values[field.name][value] : @picklist_values[field.name].key(value)
  end

  def user_field_value(field_name, field_type, condition)
    evaluate_on = User.current
    return if evaluate_on.blank?
    if condition[:field_type].eql?('custom_dropdown') && field_type == FIELD_OPTIONS_FIELD_TYPE[:drop_down]
      custom_drop_val = evaluate_on.safe_send(field_name.to_sym)
      contact_display_id(custom_drop_val, field_name)
    else
      field_name = 'location_id' if field_name.eql?('location')
      (ID_FIELDS.include?(field_name) && field_type != FIELD_TYPES[:text]) ? evaluate_on.id : evaluate_on.safe_send(field_name.to_sym)
    end
  end

  def resolve_nested_values(condition, field_values)
    category_value = field_values[condition[:value]]
    field = catalog_item_field(condition[:value])
    return condition unless field.present?
    category_value_from_cache = field.catalog_picklist_value_from_cache.detect { |x| x[:value] == category_value }
    condition[:value] = category_value_from_cache[:id]
    nested_child_display_id(condition, field_values, category_value_from_cache, 0, condition[:nested_rules].length)
    condition
  end

  def nested_child_display_id(condition, field_values, field_value_from_cache, level, length)
    return condition if level >= length
    subcategory_value = field_values[condition[:nested_rules][level][:name]]
    return condition[:nested_rules][level][:value] = nil unless subcategory_value.present?
    value_from_cache = field_value_from_cache[:nested_options].detect { |x| x[:value] == subcategory_value }
    condition[:nested_rules][level][:value] = value_from_cache[:id]
    level += 1
    nested_child_display_id(condition, field_values, value_from_cache, level, length)
  end

  def fetch_record(lego_entity, filter, search_term, next_page_link = nil)
    records = (!search_term || search_term.length <= 1) ? fetch_paginated_lego_records(lego_entity, next_page_link, filter) : search_lego_records_by_cond(lego_entity, filter, search_term, @lego_entity_data, next_page_link)
    Rails.logger.info "LEGO records for service item #{records} for filter #{filter} entity #{lego_entity}"
    @link = records.links['next']['href'] if records.links.present? && records.links.dig('next', 'href').present?
    records.is_a?(LegoRecords) ? records.data : []
  end

  def catalog_item_field(field_name)
    return if @form_fields.blank?
    @form_fields.each { |item_field| @form_fields.concat(item_field.sec_fields) if item_field.has_section? } if @service_item.present? && !@service_item.is_a?(EmployeeOnboardingFormField)
    @form_fields.detect { |field| field_name.eql?(form_field_name(field)) }
  end

  def form_field_name(field)
    field.try(:field_name) || field.try(:name)
  end

  def arrays_equal?(first_array, second_array)
    (first_array & second_array).length == first_array.length
  end

  def change_dropdown_filter_query(conditions, filter, lego_entity)
    enum_field_options, lookup_field_options = {}, {}
    lego_entity.fields.each do |field|
      enum_field_options[field.name] = field.field_options if field.type.eql?(FIELD_TYPES[:dropdown])
      lookup_field_options[field.name] = field.related_entity_id if field.type.eql?(FIELD_TYPES[:relationship]) && field.field_options.key?('custom_object_id')
    end
    conditions.each do |cond|
      bo_field_name = cond[:name]
      evaluate_on_value = filter[bo_field_name].is_a?(Array) ? filter[bo_field_name][0] : filter[bo_field_name]
      next if evaluate_on_value.blank?
      if enum_field_options.key?(bo_field_name)
        enum_value = enum_dropdown_values(enum_field_options[bo_field_name], evaluate_on_value, 'value')
        filter[bo_field_name] = [enum_value]
      elsif lookup_field_options.key?(bo_field_name)
        lookup_records = fetch_multiple_lego_records(lookup_field_options[bo_field_name], filter[bo_field_name])
        filter[bo_field_name] = lookup_records.data.map { |rec| rec.id } if lookup_records.present?
      end
    end
  end

  def default_field_value_hash
    @default_field_value_hash ||= {
      source: Helpdesk::TicketSource.active_sources_key_by_name,
      status: Helpdesk::TicketStatus.status_names_by_key(Account.current),
      urgency: TicketConstants::URGENCY_NAMES_BY_KEY,
      impact: TicketConstants::IMPACT_NAMES_BY_KEY,
      priority: TicketConstants::PRIORITY_NAMES_BY_KEY,
      group_id: Account.current.groups_from_cache.collect { |group| [group.id, group.name] }.to_h,
      responder_id: Account.current.agents_from_cache.collect { |agent| [agent.id, agent.name] }.to_h
    }
  end
end
