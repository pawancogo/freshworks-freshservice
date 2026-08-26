# frozen_string_literal: true
class SupportTicketValidation < ApiValidation
  include LookupFields::HandlerMethods
  include EmailParserUtil

  validate :validate_custom_fields

  def initialize(ticket, request_params)
    @module_record = ticket
    @custom_fields = (Portal.current || Account.current.main_portal_from_cache).customer_editable_ticket_fields(workspace: ticket.workspace)
    @values = request_params['custom_field'].dup
    @values.merge!(request_params.except('custom_field'))
    allow_string_param = false
    super(request_params, nil, allow_string_param)
  end

  def validate_custom_fields
    @custom_fields.each do |custom_field|
      value = @values.try(:[], custom_field.name) # assign value
      validate_bo_lookup_field(custom_field, value) if custom_field.bo_lookup?
    end
  end

  private

  def validate_bo_lookup_field(field, value)
    lookup_field = field
    lookup_value = validate_lookup_field_value(lookup_field, value, @values)
    @module_record.errors.add(field.name, message: I18n.t('validation.invalid_value')) unless lookup_value
  end
end
