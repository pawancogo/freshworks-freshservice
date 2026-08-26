# frozen_string_literal: true
class BusinessRulesTransformer < Blueprinter::Transformer
  include RestrictPlaceholdersMethods

  def transform(result_hash, object, options = {})
    user_fields.each_with_object(result_hash) do |field, hash|
      next if BusinessRules::Constants::USER_WHITELISTED_FIELDS.include?(field.name)
      hash[field.name] = object.safe_send(field.name)
    end
  end
end
