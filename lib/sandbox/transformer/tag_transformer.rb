# frozen_string_literal: true
class Sandbox::Transformer::TagTransformer
  include Sandbox::Constants

  MODIFICATION = [OPERATION_CONFLICT, OPERATION_MODIFIED]

  def transform_diff_creation_data(diff_hash, model_class)
    tag_data = diff_hash[model_class.underscore]
    tag_data.each do |operation, data|
      data.each do |key, value|
        (value.length == 1 && MODIFICATION.include?(operation)) ? tag_data[operation].delete(key) : value.delete(:tag_uses_count) if value.key?(:tag_uses_count)
      end
    end
    diff_hash
  end
end
