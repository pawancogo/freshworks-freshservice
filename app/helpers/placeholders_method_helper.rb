# frozen_string_literal: true

module PlaceholdersMethodHelper
  private

  def all_lookup_values(source, method, mod)
    return false unless (method.starts_with?(Import::CustomField::PREFIX_KEY_FIELDS['custom_lookup']) || method.starts_with?(Import::CustomField::PREFIX_KEY_FIELDS['custom_multi_lookup'])) && (method.ends_with?('_id') || method.ends_with?('_email'))
    values = source.all_lookup_field_values(:id)
    # Strip only the placeholder suffix at the end. A global gsub on '_email' breaks
    method_name = method.sub(/(_id|_email)\z/, '')
    field_name = "#{method_name}_#{source.account_id}"
    lookup_ids = values.dig(field_name)
    return lookup_ids if method.ends_with?('_id')
    lookup_email_values(field_name, method, lookup_ids, mod)
  end

  def lookup_email_values(field_name, method, lookup_ids, mod)
    data_source = get_data_source(mod, field_name)
    return unless LookupFields::Constants::USER_LOOKUP_DATASOURCES.include?(data_source)
    return Account.current.all_users.where(id: lookup_ids, deleted: false).select('email').map { |usr| usr[:email] } if method.ends_with?('_email')
  end

  def get_data_source(mod, field_name)
    mod.eql?('ticket') ? Account.current.ticket_fields_from_cache.detect { |field| !field.default && Itil::LookupMethods::LOOKUP_FIELD_TYPES.include?(field.field_type) && field.name == field_name }&.data_source : Account.current.change_fields_from_cache.detect { |field| Itil::LookupMethods::LOOKUP_FIELD_TYPES.include?(field.field_type) && field.name == field_name }&.data_source
  end
end
