# frozen_string_literal: true

class ServiceBot::TicketValidation < ::Ticket::TicketValidation
  include ::Helpdesk::Permission::Ticket
  validate :email_domain, if: -> { create_or_update? && User.current.customer? }
  validates :custom_fields, custom_field: { custom_fields:
                              {
                                validatable_custom_fields: proc { |x| ::Ticket::TicketsValidationHelper.custom_non_dropdown_fields(x) },
                                required_based_on_status: proc { |x| x.required_based_on_status? },
                                required_attribute: proc { User.current.agent? ? :required : :required_in_portal },
                                ignore_string: :allow_string_param,
                                section_field_mapping: proc { ::Ticket::TicketsValidationHelper.section_field_parent_field_mapping }
                              }
                           }
  validate :decimal_field_range, if: :create_or_update?

  def required_default_fields
    User.current.agent? ? super : requester_required_default_fields
  end

  private

  def decimal_field_range
    return if custom_fields.blank?
    custom_fields.slice(*::Ticket::TicketsValidationHelper.custom_decimal_field_names(self)).each do |field, value|
      if value > ApiConstants::MAX_VALUE_DECIMAL
        errors.add(field, :decimal_range_error, max_value: ApiConstants::MAX_VALUE_DECIMAL)
      end
    end
  end

  def email_domain
    errors.add(:email, :invalid_requester_email) unless can_create_ticket?(email)
  end

  def requester_required_default_fields
    ticket_fields.select { |field| field.default && field.required_in_portal }
  end

  def agent_scope_only?
    false
  end
end
