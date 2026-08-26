# frozen_string_literal: true
class Contract::ContractTypeFieldChoicesTransformer < Blueprinter::Transformer
  def transform(result_hash, object, options = {})
    return if object.default_field?
    return if !(object.dom_type.eql?(:dropdown) || object.dom_type.eql?(:dropdown_blank))
    contact_field_choices = if object.field_type&.to_s == 'custom_dropdown'
                              object.choices.map { |x| x[:value] }
                            else
                              []
                            end
    result_hash.merge!({choices: contact_field_choices}) unless object.name.nil?
  end
end
