# frozen_string_literal:true
module Itil::NonFilterableFieldMethods
  NON_FILTERABLE_FIELD_VIR_COL = { 'ticket' => :prefered_ff_col }

  def non_filterable_fields=(args)
    fields_hash = args[:fields_hash]
    exclude_archived = args.fetch(:exclude_archived, true)
    non_ff_columns_hash = { text_data: {}, para_data: {} }
    fields_hash.each do |field_name, field_value|
      field = all_non_filterable_fields(exclude_archived: exclude_archived)[field_name]
      next if field.blank?
      col_name = NON_FILTERABLE_FIELD_VIR_COL[module_type]
      non_ff_columns_hash[:text_data][field.safe_send(col_name)] = stringify(field_value) if field.field_type.eql?('custom_text')
      non_ff_columns_hash[:para_data][field.safe_send(col_name)] = stringify(field_value) if field.field_type.eql?('custom_paragraph')
    end
    return if non_ff_columns_hash[:text_data].blank? && non_ff_columns_hash[:para_data].blank?
    update_non_filterable_fields_data(non_ff_columns_hash)
  end

  def all_non_filterable_fields(exclude_archived: false, global_context: false)
    current_context = global_context ? account.global_workspace_from_cache : workspace
    current_context.memoized_non_filterable_ticket_fields_by_name(exclude_archived: exclude_archived)
  end

  def get_text_and_para_field_value(col_name)
    @non_filterable_values ||= begin
      return if non_filterable_data.blank?
      non_serialized_columns = non_filterable_data.slice(*Import::CustomField::NON_SERIALIZED_PARAGRAPH_FIELDS)
      non_serialized_columns.merge(non_filterable_data.text_blob.merge(non_filterable_data.paragraph_blob))
    end
    @non_filterable_values[col_name]
  end

  def retrieve_text_and_para_field_values(exclude_archived: false, global_context: false)
    all_non_filterable_fields(exclude_archived: exclude_archived, global_context: global_context).each_with_object({}) do |(field_name, field), hash|
      hash[field_name] = get_text_and_para_field_value(field.prefered_ff_col)
    end
  end

  private

  def stringify(field_value)
    field_value.present? ? field_value.to_s : nil
  end

  def update_non_filterable_fields_data(fields_data)
    build_non_filterable_data if non_filterable_data.blank?
    update_non_serialized_para_columns(fields_data)
    non_filterable_data.text_blob = sanitize_blank_values(Hash(non_filterable_data.text_blob).merge(fields_data[:text_data])).each_with_object({}) do |(k, v), hsh|
      hsh[k] = v.present? ? v[0...255] : v
    end
    non_filterable_data.paragraph_blob = sanitize_blank_values(Hash(non_filterable_data.paragraph_blob).merge(fields_data[:para_data])).each_with_object({}) do |(k, v), hsh|
      hsh[k] = v.present? ? v[0..2999] : v
    end
  end

  def sanitize_blank_values(fields_data)
    new_record? ? fields_data.select { |_, v| v.present? } : fields_data
  end

  def update_non_serialized_para_columns(fields_data)
    non_serialized_para_fields = fields_data[:para_data].extract!(*Import::CustomField::NON_SERIALIZED_PARAGRAPH_FIELDS)
    non_serialized_para_fields.each do |key, val|
      val = nil if val.blank?
      non_filterable_data.send("#{key}=", val)
    end
  end

  def save_text_and_para_fields
    return if non_filterable_data&.changes.blank?
    begin
      altered_columns, update_query = [], []
      Helpdesk::TicketTextFieldData::JSON_COLUMNS.each do |json_column|
        next unless non_filterable_data.changes.key?(json_column)
        altered_columns << "#{json_column} = JSON_MERGE_PATCH(#{json_column}, ?)"
        update_query << non_filterable_data.changes[json_column][1].to_json
      end
      Import::CustomField::NON_SERIALIZED_PARAGRAPH_FIELDS.each do |para_column|
        next unless non_filterable_data.changes.key?(para_column)
        altered_columns << "#{para_column} = ?"
        update_query << non_filterable_data.changes[para_column][1]
      end
      update_query.insert(0, altered_columns.join(','))
      Helpdesk::TicketTextFieldData.where(ticket_id: id, account_id: account.id).update_all(update_query)
    rescue => e
      raise ActiveRecord::RecordInvalid.new(self)
      NewRelic::Agent.notice_error(e)
    end
  end
end
