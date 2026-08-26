# frozen_string_literal: true

class ChangeEvaluatorTransformer < Blueprinter::Transformer
  def transform(result_hash, change, options = {})
    custom_field_values = change.custom_field_hash_v2
    lookup_fields_by_name = lookup_fields_by_name(change)
    date_field_by_name = date_fields_by_name(change)
    user_field_ids = collect_user_field_ids(custom_field_values, lookup_fields_by_name)
    user_emails_by_id = fetch_user_emails_by_id(user_field_ids)

    populate_result_hash(
      result_hash,
      custom_field_values,
      lookup_fields_by_name,
      date_field_by_name,
      user_emails_by_id
    )
  end

  private

  def lookup_fields_by_name(change)
    change.workspace.all_change_fields_from_cache.select(&:all_lookup_field?).index_by(&:name)
  end

  def date_fields_by_name(change)
    change.workspace.all_change_fields_from_cache.select { |field| field.field_type == 'custom_date' }.index_by(&:name)
  end

  def collect_user_field_ids(custom_field_values, lookup_fields_by_name)
    custom_field_values.map do |custom_field_value|
      field = lookup_fields_by_name[custom_field_value[:name]]
      next unless field&.user_lookup_field?
      value = custom_field_value[:value]
      if value.is_a?(Array)
        value.map { |hsh| hsh[:id] }
      else
        value
      end
    end.flatten.compact.uniq
  end

  def fetch_user_emails_by_id(user_field_ids)
    return {} if user_field_ids.blank?
    Account.current.all_users.where(id: user_field_ids, deleted: false).pluck(:id, :email).to_h
  end

  def extract_value_and_ids(value)
    if value.is_a?(Array)
      [value.collect { |hsh| hsh[:text] || hsh[:value] }&.join(', '), value.collect { |hsh| hsh[:id] }&.join(', ')]
    elsif value.is_a?(Hash)
      [value[:text] || value[:value], value[:id]]
    else
      [value, value]
    end
  end

  def populate_result_hash(result_hash, custom_field_values, lookup_fields_by_name, date_field_by_name, user_emails_by_id)
    (custom_field_values || []).each do |custom_field_value|
      field_name = custom_field_value[:name]
      lookup_field = (lookup_fields_by_name || {})[field_name]
      date_field = (date_field_by_name || {})[field_name]
      value, ids = extract_value_and_ids(custom_field_value[:value])

      if handle_date_field(result_hash, field_name, date_field, custom_field_value[:value])
        next
      elsif handle_lookup_field(result_hash, field_name, lookup_field, value, ids, user_emails_by_id)
        next
      else
        handle_default_field(result_hash, field_name, value)
      end
    end
  end

  private

  def handle_date_field(result_hash, field_name, date_field, value)
    if date_field && value.respond_to?(:utc)
      result_hash[field_name.to_sym] = value&.utc
      true
    else
      false
    end
  end

  def handle_lookup_field(result_hash, field_name, lookup_field, value, ids, user_emails_by_id)
    return false unless lookup_field
    result_hash[field_name.to_sym] = value
    result_hash["#{field_name}_id".to_sym] = ids
    if lookup_field.respond_to?(:user_lookup_field?) && lookup_field.user_lookup_field?
      emails = Array(ids).filter_map { |id| (user_emails_by_id || {})[id.to_i] }
      result_hash["#{field_name}_email".to_sym] = emails&.join(', ')
    end
    true
  end

  def handle_default_field(result_hash, field_name, value)
    result_hash[field_name.to_sym] = value
  end
end
