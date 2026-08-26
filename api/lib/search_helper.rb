module SearchHelper
  def lookup_and_change_params
    params[:search_conditions] = {}
    flexilookup = searchable_text_ff_fields
    (params.keys & (flexilookup.keys | ::Ticket::ApiTicketConstants::SEARCH_ALLOWED_DEFAULT_FIELDS)).each do |field|
      search_key = flexilookup[field] || field
      set_search_conditions(search_key, params[field].to_s.split(','))
    end
  end

  def searchable_text_ff_fields
    @ff ||= (current_context || Account.current).all_ticket_fields_from_cache.select { |field| %w(custom_text nested_field custom_dropdown).include?(field.field_type) }.each_with_object({}) do |data, hsh|
      hsh[data.field_display_name] = (data.global_field? || data.field_type.eql?('custom_text')) ? data.prefered_ff_col : data.column_name
    end
  end

  def set_search_conditions(key, value)
    value = [*value]
    value.compact!
    params[:search_conditions][key] = value unless value.blank?
  end
end
