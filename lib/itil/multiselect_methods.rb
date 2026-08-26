# frozen_string_literal:true
module Itil::MultiselectMethods
  include Itil::LookupMultiselectCommonMethods
  MS_MODULE_COL = {'ticket' => :prefered_ff_col , 'change' => :column_name}
  PARENT_MAPPING = {'ticket' => 'tickets', 'change' => 'itil_changes'}
  MS_TABLES = {'ticket' => 'helpdesk_ticket_ms_values', 'change' => 'itil_change_ms_values'}

  # includes all states of multiselect fields
  def multi_select_data(fetch_type = nil, table_view = false, central_data = false, unescape_html = true)
    msf_field_data = {}
    all_multi_select_fields.each do |field_name, field|
      msf_value = (((module_type == 'ticket') || (module_type == 'change')) && preloaded_data.present? && !field.multi_select_field?) ? retrieve_preloaded_ms_data(field, preloaded_data) : multi_select_field_values(field_name, unescape_html)
      next if msf_value.nil?
      msf_field_data[field_name] = fetch_multiselect_data(field, msf_value, fetch_type, table_view, central_data)
    end
    msf_field_data
  end

  # includes only active multiselect fields
  def active_ticket_multiselect_fields_data(fetch_type: nil, table_view: false, central_data: false, unescape_html: true, global_context: false)
    msf_field_data = {}
    active_ticket_multi_select_fields(global_context).each do |field_name, field|
      msf_value = (module_type == 'ticket' && preloaded_data.present? && !field.multi_select_field?) ? retrieve_preloaded_ms_data(field, preloaded_data) : multi_select_field_values(field_name, unescape_html)
      msf_value = msf_value || []
      msf_field_data[field_name] = fetch_multiselect_data(field, msf_value, fetch_type, table_view, central_data)
    end
    msf_field_data
  end

  # rubocop:disable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity, Metrics/AbcSize
  def fetch_multiselect_data(field, msf_value, fetch_type = nil, table_view = false, central_data = false)
    return msf_value if central_data
    is_multi_lookup = ((module_type == 'ticket' || module_type == 'change') && field.multi_lookup_field?)
    if fetch_type.eql?(:id) && msf_value.present?
      msf_value.map { |data| data[:id] }
    elsif fetch_type.eql?(:value) # fetch :value for table view(value for drop & lookup) and api(id for lookup & value for drop)
      type = is_multi_lookup ? :id : :text
      (table_view && is_multi_lookup) ? msf_value.map { |data| data[:value] } : msf_value.map { |data| data[type] }
    elsif fetch_type.eql?(:value_as_str)
      type = is_multi_lookup ? :value : :text
      msf_value.map { |data| data[type] }.join(', ')
    elsif fetch_type.eql?(:ember_field) && msf_value.present?
      return msf_value.join(', ') if msf_value.empty?
      is_multi_lookup = ((module_type == 'ticket' || module_type == 'change') && field.multi_lookup_field?)
      if is_multi_lookup
        field.lookup_location_field? ? msf_value.map { |data| { id: data[:id], name: data[:value] } } : msf_value
      else
        msf_value.map { |data| data[:text] }
      end
    else
      msf_value
    end
  end
  # rubocop:enable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity, Metrics/AbcSize

  def all_multi_select_fields
    if module_type.eql?('ticket') || module_type.eql?('change')
      workspace.safe_send("#{module_type}_multi_select_fields_from_cache").merge(workspace.safe_send("memoized_#{module_type}_multi_lookup_fields"))
    else
      workspace.safe_send("#{module_type}_multi_select_fields_from_cache")
    end
  end

  def active_ticket_multi_select_fields(global_context = false)
    current_context = global_context ? account.global_workspace_from_cache : workspace
    ms_fields = current_context.ticket_multi_select_fields_from_cache(exclude_archived: true)
    ms_fields.merge(current_context.memoized_ticket_multi_lookup_fields(exclude_archived: true))
  end

  def multi_select_field_values(field_name = nil, unescape_html = true)
    return [] if multi_select_values&.multi_dropdown_data.blank?
    memoized_all_multiselect_values(unescape_html: unescape_html)
    @multi_select_values[field_name] || []
  end

  def memoized_all_multiselect_values(unescape_html: true) # this is used for search as well.
    @multi_select_values ||= begin
      @field_data = multi_select_values&.multi_dropdown_data
      @value_hash = {}
      @datasource_value_hash = {}
      @bo_value_hash = {}
      render_multiselect_values(multiselect_choices, unescape_html)
      @value_hash.merge!(get_source_values_for_multi_choices(@datasource_value_hash))
      @value_hash.merge!(bo_values(@bo_value_hash)) if Account.current.custom_lookup_supported_for?(module_type) && @bo_value_hash.present?
      @value_hash
    end
  end

  def render_multiselect_values(options_map, unescape_html)
    memoized_multi_select_fields = workspace.safe_send("memoized_all_#{module_type}_multi_select_fields")
    # To retrieve multiselect dropdown choices values
    @field_data.each do |name, options|
      field = memoized_multi_select_fields[name]
      next unless field
      resolved_multiselect_data(field, options, options_map, unescape_html)
    end
  end

  # Legacy and Ember same method is used
  # unescape choice handling is required for Legacy but not for ember
  def resolved_multiselect_data(field, options, options_map, unescape_html)
    resolved_data = []
    if field.multi_select_field?
      options.each do |op|
        next unless options_map[op]
        text = (module_type == 'change') ? options_map[op] : CustomTranslate.label(options_map[op])
        resolved_data << { id: op, text: unescape_html ? Nokogiri::HTML(text).text : text }
      end
      @value_hash[field.name] = resolved_data if field.present?
    elsif field.multi_lookup_field?
      if Account.current.custom_lookup_supported_for?(module_type) && field.bo_lookup?
        datasource = field.bo_id
        @bo_value_hash[datasource] ||= {}
        @bo_value_hash[datasource][field.name] = @field_data[field.prefered_ff_col]
      else
        datasource = LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[field.data_source]
        @datasource_value_hash[datasource] ||= {}
        @datasource_value_hash[datasource][field.name] = @field_data[field.prefered_ff_col]
      end
    end
  end

  def multiselect_choices
    picklist_model = module_type.eql?('ticket') ? 'Helpdesk::PicklistValue' : 'Itil::PicklistValue'
    # handled to get only multiselect picklist values from multi_dropdown_data
    multi_drop_keys = workspace.safe_send("memoized_#{module_type}_multi_select_fields")
    selected_options = @field_data.select { |k, _v| k.in?(multi_drop_keys) }.values.flatten
    options_map = ActiveRecord::Base.const_get(picklist_model).values_by_display_ids(selected_options).each_with_object({}) { |k, hash| hash[k.display_id] = k.value }
    options_map.merge!({ -1 => CGI.unescapeHTML('INVALID_CHOICE') })
  end

  # the below methods is a wrapper for workflow. instead of method missing this will be called.
  def multi_select_fields(value)
    column = MS_MODULE_COL[module_type]
    @multi_select_fields ||= all_multi_select_fields.values.map(&column)
    property = safe_send("#{module_type}_column_name", value[:name]) ? value[:name] : value.dig(:column_name) # handling this with name/column_name as condition data contains column name in name/column_name key.
    multi_select_values&.multi_dropdown_data&.dig(property) || nil if @multi_select_fields.include?(property)
  end

  def remove_from_ms=(value)
    delta_option_handle(value, 'remove')
  end

  def add_to_ms=(value)
    delta_option_handle(value, 'add')
  end

  def ticket_column_name(value)
    value.starts_with?(Import::CustomField::MSF_VIR_COL_PREFIX[:ticket]) || value.starts_with?(Import::CustomField::MSF_VIR_COL_PREFIX[:gf_ticket])
  end

  def change_column_name(value)
    value.starts_with?(Itil::ChangeField::MSCF_COL_PREFIX) || value.starts_with?(Itil::ChangeField::GF_MSCF_COL_PREFIX)
  end

  # rubocop:disable Metrics/AbcSize
  def delta_option_handle(value, operation)
    column = MS_MODULE_COL[module_type]
    @multi_select_fields ||= all_multi_select_fields.values.map(&column)
    property = value[:name].split('___')[1]
    val = value[:value]
    return unless @multi_select_fields.include?(property) || val.present?
    values = val.is_a?(Array) ? val.map(&:to_i) : val.split(',').map(&:to_i)
    ms_row = multi_select_values.present? ? multi_select_values : build_multi_select_values
    data = ms_row.multi_dropdown_data
    if operation.eql?('add')
      val = data[property].present? ? data[property].concat(values) : values
    else
      return unless data[property].present?
      val = data[property] - values
    end
    self.update_to_ms = { name: property, value: val }
  end
  # rubocop:enable Metrics/AbcSize

  def update_to_ms=(values)
    column = MS_MODULE_COL[module_type]
    @multi_select_fields ||= all_multi_select_fields.values.map(&column)
    data = { values[:name] => values[:value] }
    data.each do |k, value|
      data[k] = (value.is_a?(Array) ? value.reject(&:blank?).map(&:to_i) : value.split(',').map(&:to_i)).uniq if @multi_select_fields.include?(k) && value
    end
    update_ms_value_data(data)
  end

  def multi_select_fields=(values)
    ms_columns = {}
    values.each do |k, value|
      field = all_multi_select_fields[k]
      ms_columns[field.prefered_ff_col] = (value.is_a?(Array) ? value.reject(&:blank?).map(&:to_i) : value.split(',').map(&:to_i)).uniq if field.present? && value
    end
    update_ms_value_data(ms_columns)
  end

  def update_ms_value_data(data)
    if multi_select_values.present?
      ms_row = multi_select_values
    else
      data.reject! { |_, v| !v.present? }
      return unless data.present?
      ms_row = build_multi_select_values
    end
    @multi_select_values = nil
    ms_row.multi_dropdown_data = ms_row.multi_dropdown_data.merge(data).select { |_, v| v.present? }
  end

  def multi_select_changed?
    return true if @model_changes.present? && @model_changes.key?(:multi_select_changes)
  end

  def ms_column_query(col_names)
    col_names = col_names&.map { |col_name| "'$.#{col_name}'" }.join(', ')
    ms_table = MS_TABLES[@module_type]
    "JSON_EXTRACT(#{ms_table}.multi_dropdown_data, #{col_names} ) IS NOT NULL"
  end

  # Update-only persist via JSON_MERGE_PATCH (mirrors save_text_and_para_fields). Create inserts the row via
  # default has_one behavior (new associated records saved on parent save; updates to existing rows are not autosaved).
  # Import, workspace migration, and other paths may call this directly without saving the ticket.
  def save_multi_select_fields
    return if skip_save_multi_select_fields?

    persist_ticket_multi_select_dropdown_data!
  rescue StandardError => e
    NewRelic::Agent.notice_error(e)
    raise ActiveRecord::RecordInvalid.new(self)
  end

  private

  def skip_save_multi_select_fields?
    return true unless module_type.eql?('ticket')
    return true if multi_select_values.blank?

    multi_select_values.changes.blank? || !multi_select_values.changes.key?(:multi_dropdown_data)
  end

  def persist_ticket_multi_select_dropdown_data!
    ms_row = multi_select_values
    if ms_row.new_record?
      ms_row.assign_attributes(ticket_id: id, account_id: account_id)
      ms_row.save!(touch: false)
    else
      apply_ticket_multi_select_json_updates(ms_row)
    end
    reset_multi_select_values_memoization
  end

  # MERGE_PATCH applies the full in-memory blob (changes[][1]). Keys cleared in the UI are dropped from that
  # blob by update_ms_value_data (.select present), so removed columns need JSON_REMOVE before merge.
  def apply_ticket_multi_select_json_updates(ms_row)
    old_hash, new_hash = multiselect_change_hashes(ms_row)
    json_expr = multiselect_json_expr_with_removals(old_hash, new_hash)
    ticket_ms_values_scope.update_all(multiselect_merge_patch_update_query(json_expr, new_hash))
  end

  def multiselect_change_hashes(ms_row)
    old_val, new_val = ms_row.changes[:multi_dropdown_data]
    [multiselect_dropdown_hash(old_val), multiselect_dropdown_hash(new_val)]
  end

  def multiselect_json_expr_with_removals(old_hash, new_hash)
    removed_keys = old_hash.keys - new_hash.keys
    return 'multi_dropdown_data' if removed_keys.blank?

    paths = removed_keys.map { |key| "'$.#{key}'" }.join(', ')
    "JSON_REMOVE(multi_dropdown_data, #{paths})"
  end

  def multiselect_merge_patch_update_query(json_expr, new_hash)
    if new_hash.present?
      ["multi_dropdown_data = JSON_MERGE_PATCH(#{json_expr}, ?)", new_hash.to_json]
    else
      ["multi_dropdown_data = #{json_expr}"]
    end
  end

  def multiselect_dropdown_hash(value)
    return {} if value.blank?

    parsed = value.is_a?(String) ? JSON.parse(value) : value
    Hash(parsed)
  rescue JSON::ParserError
    {}
  end

  def ticket_ms_values_scope
    Helpdesk::TicketMsValue.where(ticket_id: id, account_id: account_id)
  end

  def reset_multi_select_values_memoization
    ms_assoc = association(:multi_select_values)
    if ms_assoc.loaded? && ms_assoc.target.try(:persisted?)
      ms_assoc.target = ticket_ms_values_scope.first
    else
      ms_assoc.reset
    end
    remove_instance_variable(:@multi_select_values) if instance_variable_defined?(:@multi_select_values)
  end

  def retrieve_preloaded_ms_data(field, preloaded_values)
    field_value = multi_select_values&.multi_dropdown_data&.dig(field.prefered_ff_col)
    return [] if field_value.blank?
    datasource = field.bo_lookup? ? field.bo_id : LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[field.data_source]
    preloaded_values[datasource].select { |data|  field_value.include?(data[:id]) } if preloaded_values[datasource]
  end
end
