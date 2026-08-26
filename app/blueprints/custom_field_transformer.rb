class CustomFieldTransformer < Blueprinter::Transformer
  def transform(result_hash, object, options = {})
    result_hash.merge!(object.custom_fields_hash(options)) if options[:transform_custom_fields]
    name_mapping = options[:mapping]
    type_cast_num_to_str = options[:type_cast_num_to_str]
    if name_mapping.present?
      custom_field_hash = object.custom_field_via_cache.each_with_object({}) do |(k, v), hsh|
        hsh[name_mapping[k]] = handle_formatting(v) if name_mapping[k]
        hsh[name_mapping[k]] = v.to_s if v && type_cast_num_to_str && object.custom_number_field_name_hash[k]
      end
    end
    result_hash.tap { |result_hash| result_hash[:custom_fields] = custom_field_hash || {} }
  end

  def handle_formatting(value)
    self.class.unescape_html_string_for(value)
  end

  def self.unescape_html_string_for(value)
    return CGI.unescapeHTML(value) if value.kind_of?(String)
    value
  end
end
