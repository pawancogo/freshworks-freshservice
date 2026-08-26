# frozen_string_literal: true
class FieldFinder::CustomFinder::Contact < FieldFinder
  def find
    result = default_value_required?
    contact_field = fetch_contact_field(field_id)
    result.concat(fetch_results(contact_field))
    super(result)
  end

  private

  def fetch_results(contact_field)
    fetch_custom_drop_down_values contact_field
  end

  def fetch_contact_field(field_id)
    Account.current.contact_form.contact_fields_from_cache.detect { |field| field.id == field_id }
  end

  def fetch_custom_drop_down_values(contact_field)
    paginate_items(contact_field.custom_field_choices.where(query_condition)).collect { |c| { name: CGI.unescapeHTML(c.value), id: c.value.to_sym } } unless contact_field.nil?
  end
end
