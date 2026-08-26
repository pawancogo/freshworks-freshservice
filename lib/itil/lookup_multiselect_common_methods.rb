# frozen_string_literal:true
module Itil::LookupMultiselectCommonMethods
  LOOKUP_CLASS = {'ticket' => 'Helpdesk::TicketAdditionalData', 'change' => 'Itil::ChangeAdditionalData'}
  TICKET_MODULE_NAME = 'ticket'
  CHANGE_MODULE_NAME = 'change'
  # this method is to used to push multiselect, lookup and multilookup data to ES.
  def multi_select_hash
    @es_hash_values ||= begin
      @es_values = {ids: [], values: [], lookup_values: [], filled_field_ids: [], lookup_hash: {}}
      multiselect_es_hash # to push multiselect and multilookup data
      lookup_es_hash(@es_values) if module_type.eql?('ticket') || module_type.eql?('change')
      {ids: @es_values[:ids].flatten.compact, values: @es_values[:values].flatten.compact, lookup_values: @es_values[:lookup_values].flatten.compact, filled_field_ids: @es_values[:filled_field_ids].flatten.compact, lookup_hash: @es_values[:lookup_hash]}
    end
  end

  def ms_and_lookup_hash
    @es_ms_values ||= begin
      @es_ms_and_lookup_values = {ids: [], values: [], ms_ids: [], ms_values: [], lookup_values: [], filled_field_ids: [], lookup_hash: {}}
      ms_drop_hash
      lookup_es_hash(@es_ms_and_lookup_values)
      {ms_ids: @es_ms_and_lookup_values[:ms_ids].flatten.compact, ms_values: @es_ms_and_lookup_values[:ms_values].flatten.compact, lookup_ids: @es_ms_and_lookup_values[:ids].flatten.compact, lookup_values: @es_ms_and_lookup_values[:values].flatten.compact}
    end
  end

  def all_lookup_fields(mod = 'ticket')
    Account.current.safe_send("memoized_#{mod}_multi_lookup_fields").merge(Account.current.safe_send("memoized_#{mod}_lookup_fields"))
  end

  def preloaded_data
    RequestStore.store["#{module_type}_lookup_meta_data"]
  end

  def all_multiselect_fields
    Account.current.ticket_multi_select_fields_from_cache.merge(Account.current.memoized_ticket_multi_lookup_fields)
  end

  def self.lookup_feature_enabled?(module_name)
    module_name == TICKET_MODULE_NAME || module_name == CHANGE_MODULE_NAME
  end

  def all_ws_lookup_fields(mod = 'ticket')
    workspace.safe_send("memoized_#{mod}_multi_lookup_fields").merge(workspace.safe_send("memoized_#{mod}_lookup_fields"))
  end

  private

  def ms_drop_hash
    return if multi_select_values&.multi_dropdown_data.blank?
    memoized_all_multiselect_values.each do |key, value|
      field = all_multi_select_fields[key]
      next unless field
      ms_ids = multiselect_ids(value)
      if field.multi_select_field?
        @es_ms_and_lookup_values[:ms_ids].push(ms_ids)
        @es_ms_and_lookup_values[:ms_values].push(value.map { |x| x.dig(:text) })
      elsif field.multi_lookup_field?
        multilookup_values = generate_multilookup_id(field, ms_ids)
        @es_ms_and_lookup_values[:values].push(value.map { |x| x.dig(:value) })
        @es_ms_and_lookup_values[:ids].push(multilookup_values)
      end
    end
  end

  def multiselect_es_hash
    return if multi_select_values&.multi_dropdown_data.blank?
    memoized_all_multiselect_values.each do |key, value|
      field = all_multi_select_fields[key]
      next unless field && value
      @es_values[:filled_field_ids] << field.id if advanced_search_format?
      ms_ids = multiselect_ids(value)
      multilookup_values = generate_multilookup_id(field, ms_ids)
      if field.multi_select_field?
        advanced_search_format? ? @es_values[:ids].push(multilookup_values) : @es_values[:ids].push(ms_ids)
        @es_values[:values].push(value.map { |x| x.dig(:text) })
      elsif field.multi_lookup_field?
        @es_values[:values].push(value.map { |x| x.dig(:value) })
        @es_values[:ids].push(multilookup_values)
      end
    end
  end

  def lookup_es_hash(hash_values)
    return if RequestStore.store[:search_results].blank? && additional_data.blank?
    memoized_lookup_values.each do |l_key, l_value|
      field_name = trim_field_name(l_key)
      next unless l_value
      if advanced_search_format?
        lookup_field = all_ws_lookup_fields(module_type)[l_key]
        hash_values[:filled_field_ids] << lookup_field.id if !l_value.dig(:value).eql?(Search::Utils::UNASSIGNED_VALUE) && lookup_field.present?
        hash_values[:lookup_hash][lookup_field.prefered_ff_col.gsub('bigint', 'string').to_sym] = l_value.dig(:value) if !l_value.dig(:value).eql?(Search::Utils::UNASSIGNED_VALUE) && lookup_field.present?
      end
      lookup_value = "#{field_name}_#{l_value.dig(:id)}"
      hash_values[:ids] << lookup_value
      hash_values[:lookup_values] << lookup_value
      hash_values[:values] << l_value.dig(:value)
    end
  end

  def generate_multilookup_id(field, ms_ids)
    field_name = trim_field_name(field.name)
    ms_ids.map { |a| a.to_s.prepend("#{field_name}_") }
  end

  def trim_field_name(field_name)
    field_name[0..field_name.rindex('_') - 1]
  end

  def multiselect_ids(value)
    value.map { |x| x.dig(:id) }
  end

  def advanced_search_format?
    %w(ticket change).include?(module_type)
  end
end
