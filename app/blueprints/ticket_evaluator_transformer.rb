# frozen_string_literal: true

class TicketEvaluatorTransformer < Blueprinter::Transformer
  def transform(result_hash, ticket, options = {})
    context = build_context(ticket)
    populate_result_hash(result_hash, context)
  end

  private

  def build_context(ticket)
    custom_field_values = ticket.active_custom_fields_values(:value_as_str)
    all_lookup_fields_by_name = lookup_fields_by_name(ticket)
    loop_field_id_values = ticket.all_lookup_field_values(:id)
    {
      custom_field_values: custom_field_values,
      all_lookup_fields_by_name: all_lookup_fields_by_name,
      date_fields_by_name: date_fields_by_name(ticket),
      loop_field_id_values: loop_field_id_values,
      user_emails_by_id: fetch_user_emails_by_id(
        collect_user_field_ids(custom_field_values, all_lookup_fields_by_name, loop_field_id_values)
      )
    }
  end

  def lookup_fields_by_name(ticket)
    ticket.workspace.ticket_fields_from_cache.select(&:all_lookup_field?).index_by(&:name)
  end

  def date_fields_by_name(ticket)
    ticket.workspace.ticket_fields_from_cache.select { |field| field.field_type == 'custom_date' }.index_by(&:name)
  end

  def collect_user_field_ids(custom_field_values, all_lookup_fields_by_name, loop_field_id_values)
    custom_field_values.keys.select do |field_name|
      field = all_lookup_fields_by_name[field_name]
      field&.user_data_source?
    end.flat_map { |field_name| loop_field_id_values[field_name] }.uniq
  end

  def fetch_user_emails_by_id(user_field_ids)
    return {} if user_field_ids.blank?
    Account.current.all_users.where(id: user_field_ids, deleted: false).pluck(:id, :email).to_h
  end

  def populate_result_hash(result_hash, context)
    (context[:custom_field_values] || {}).each do |field_name, value|
      date_field = (context[:date_fields_by_name] || {})[field_name]
      lookup_field = (context[:all_lookup_fields_by_name] || {})[field_name]
      loop_field_id_values = (context[:loop_field_id_values] || {})[field_name]
      user_emails_by_id = context[:user_emails_by_id] || {}

      if handle_date_field(result_hash, field_name, date_field, value)
        next
      elsif handle_lookup_field(result_hash, field_name, lookup_field, value, loop_field_id_values, user_emails_by_id)
        next
      else
        handle_default_field(result_hash, field_name, value)
      end
    end
  end

  private

  def handle_date_field(result_hash, field_name, date_field, value)
    if date_field && !date_field.date_only? && value.respond_to?(:utc)
      result_hash[field_name.to_sym] = value.utc
      true
    elsif date_field && date_field.date_only?
      result_hash[field_name.to_sym] = value
      true
    else
      false
    end
  end

  def handle_lookup_field(result_hash, field_name, lookup_field, value, loop_field_id_values, user_emails_by_id)
    return false unless lookup_field
    result_hash[field_name.to_sym] = value
    field_value = loop_field_id_values
    result_hash["#{field_name}_id".to_sym] = field_value.is_a?(Array) ? field_value&.join(', ') : field_value
    if lookup_field.user_data_source?
      ids = field_value || []
      ids = [ids] unless ids.is_a?(Array)
      emails = ids.filter_map do |id|
        user_emails_by_id[id] || user_emails_by_id[id.to_s] || user_emails_by_id[id.to_i]
      end
      result_hash["#{field_name}_email".to_sym] = emails&.join(', ')
    end
    true
  end

  def handle_default_field(result_hash, field_name, value)
    result_hash[field_name.to_sym] = value
  end
end
