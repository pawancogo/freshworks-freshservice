# frozen_string_literal: true

class ReleaseEvaluatorTransformer < Blueprinter::Transformer
  def transform(result_hash, release, options = {})
    custom_field_values = release.custom_field_hash_v2
    custom_field_values.each do |custom_field_value|
      field_display_name = custom_field_value[:name]
      if custom_field_value[:type].eql?('date') && custom_field_value[:value].respond_to?(:utc)
        result_hash[field_display_name.to_sym] = custom_field_value[:value]&.utc
      else
        result_hash[field_display_name.to_sym] = custom_field_value[:value]
      end
    end
  end
end
