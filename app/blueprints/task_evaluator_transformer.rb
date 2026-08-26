# frozen_string_literal: true

class TaskEvaluatorTransformer < Blueprinter::Transformer
  def transform(result_hash, task, options = {})
    custom_field_values = task.custom_field_hash_v2
    custom_field_values.each do |custom_field_value|
      field_value = custom_field_value[:value]
      field_value = field_value&.utc if custom_field_value[:type].eql?('date') && field_value.respond_to?(:utc)
      result_hash[custom_field_value[:name].to_sym] = field_value
    end
  end
end
