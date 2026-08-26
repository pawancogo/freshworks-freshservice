# frozen_string_literal: true

module SanitizeSerializeValues
  private

  def sanitize_hash_values(inputs_hash)
    inputs_hash.each do |key, value|
      inputs_hash[key] = sanitize_value(value)
    end
  end

  def sanitize_array_values(inputs_array)
    inputs_array.each_with_index do |value, index|
      inputs_array[index] = sanitize_value(value)
    end
  end

  def sanitize_value(value)
    if value.is_a?(Array)
      sanitize_array_values(value)
    elsif ParamsHelper.hash_like?(value)
      sanitize_hash_values(value)
    elsif value.is_a?(String)
      RailsSanitizer.full_sanitizer.sanitize(value)
    else
      value
    end
  end

  def onboarding_form?
    form_name == 'employee_onboarding_form'
  end

  def sanitize_values_based_on_form(value)
    onboarding_form? ? CGI.unescapeHTML(value).try(:gsub, '<', '&lt;') : CGI.escapeHTML(CGI.unescapeHTML(value)).try(:gsub, /&amp;|&quot;|&#39;|&gt;/, '&amp;' => '&', '&gt;' => '>', '&#39;' => "'", '&quot;' => '"')
  end

  def sanitize_hash_amp_values(inputs_hash)
    inputs_hash.each do |key, value|
      inputs_hash[key] = sanitize_values_based_on_form(value)
    end
  end

  def sanitize_array_amp_values(inputs_array)
    inputs_array.each_with_index do |value, index|
      inputs_array[index] = sanitize_values_based_on_form(value)
    end
  end

  def sanitize_amp_value(value)
    if value.is_a?(Array)
      sanitize_array_amp_values(value)
    elsif ParamsHelper.hash_like?(value)
      sanitize_hash_amp_values(value)
    elsif value.is_a?(String)
      sanitize_values_based_on_form(value)
    else
      value
    end
  end

  def sanitize_amp_html_params
    field_name = params[cname]['fields']&.keys || []
    fields = Account.current.send(form_name).active_fields.select { |field| field  if field.choice_dependency_field? }.map { |field| field.name } & field_name
    params[cname]['fields'].each do |key, _value|
      params[cname]['fields'][key] = sanitize_amp_value(params[cname]['fields'][key]) if fields.include?(key)
    end
  end
end
