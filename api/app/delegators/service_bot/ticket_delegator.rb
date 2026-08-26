# frozen_string_literal: true

class ServiceBot::TicketDelegator < ::Ticket::TicketDelegator
  validates :custom_field_via_mapping_with_category,  custom_field: { custom_field_via_mapping_with_category:
                              {
                                validatable_custom_fields: proc { |x| ::Ticket::TicketsValidationHelper.custom_dropdown_fields(x) },
                                drop_down_choices: proc { |x| ::Ticket::TicketsValidationHelper.custom_dropdown_field_choices(current_context: x.current_context) },
                                multiselect_drop_down_choices: proc { |x| ::Ticket::TicketsValidationHelper.custom_multiselect_dropdown_field_choices(current_context: x.current_context) },
                                category_field_choices: proc { ::Ticket::TicketsValidationHelper.default_category_field_choices },
                                nested_field_choices: proc { |x| ::Ticket::TicketsValidationHelper.custom_nested_field_choices(current_context: x.current_context) },
                                required_based_on_status: proc { |x| x.required_based_on_status? },
                                required_attribute: proc { User.current.agent? ? :required : :required_in_portal },
                                section_field_mapping: proc { ::Ticket::TicketsValidationHelper.section_field_parent_field_mapping }
                              }
                            }, if: -> { ticket_fields }

  private

  def agent_scope_only?
    false
  end
end
