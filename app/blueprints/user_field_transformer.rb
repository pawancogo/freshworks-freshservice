# frozen_string_literal: true

class UserFieldTransformer < Blueprinter::Transformer
  def transform(result_hash, object, options = {})
    if !Account.current.old_sandbox?
      freshid_fields = Account.current.contact_form.support_portal_freshid_fields
    else
      freshid_fields = Account.current.contact_form.freshid_fields
    end
    fields = freshid_fields.each_with_object({}) do |field, hash|
      hash[field.name] = field.name.eql?('language') ? I18n.name_for_locale(object.safe_send(field.name)) : object.safe_send(field.name)
    end
    result_hash.merge!(freshid_fields: fields)
  end
end
