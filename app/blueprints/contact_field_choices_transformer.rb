# frozen_string_literal: true
class ContactFieldChoicesTransformer < Blueprinter::Transformer
  def transform(result_hash, object, options = {})
    return if !(object.dom_type.eql?(:dropdown) || object.dom_type.eql?(:dropdown_blank))
    contact_field_choices = case object.field_type.to_s
                            when 'default_language', 'default_time_zone'
                              object.choices.map { |x| x.values.reverse }.to_h
                            when 'custom_dropdown'
                              object.choices.map { |x| x[:value] }
                            else
                              []
                            end
    result_hash.merge!({choices: contact_field_choices})
  end
end
