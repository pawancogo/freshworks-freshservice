# frozen_string_literal: true

class FieldTransformer < Blueprinter::Transformer
  def transform(result_hash, object, options = {})
    transformed_result = Account.current.ticket_fields_from_cache.each_with_object([]) do |field, arr|
      next if !field.is_default_field? || field.name == 'requester'
      arr.push({ name: field.name, label: field.translated_label_in_portal, displayed_to_customer: field.visible_in_portal })
      if field.category_field?
        field.nested_ticket_fields.each do |nested_field|
          arr.push({ name: nested_field.name, label: nested_field.translated_label_in_portal, displayed_to_customer: field.visible_in_portal })
        end
      end
    end
    result_hash['meta'] ||= {}
    result_hash['meta']['field_info'] = transformed_result.push({ name: 'due_by', label: I18n.t('ticket_due_by_time'), displayed_to_customer: true }, { name: 'requester', label: I18n.t('ticket.requester'), displayed_to_customer: true })
  end
end
