module Ticket::Channel
  class TicketsController < ::Ticket::TicketsController

    private

    def validate_params
      # We are obtaining the mapping in order to swap the field names while rendering(both successful and erroneous requests), instead of formatting the fields again.
      @name_mapping = ::Ticket::TicketsValidationHelper.name_mapping(@ticket_fields) # -> {:text_1 => :text}
      set_default_values
      params_hash = params[cname].merge(statuses: Helpdesk::TicketStatus.status_objects_from_cache(current_account), ticket_fields: @ticket_fields)
      ticket = ::Ticket::TicketValidation.new(params_hash, @item, string_request_params?)
      render_custom_errors(ticket, true) unless ticket.valid?(original_action_name.to_sym)
    end

    def validatable_ticket_fields
      @ticket_fields = Account.current.ticket_fields_from_cache
      @ticket_fields.each do |field|
        field.required = false
      end
    end

    # passed in ticket delegatory initialisation in Ticket::TicketsController#delegator_validation
    def from_channel_api?
      true
    end

    def permitable_fields(custom_fields)
      "::Ticket::ApiTicketConstants::#{original_action_name.upcase}_FIELDS".constantize | ['custom_fields' => custom_fields]
    end

    def accessible_permit_keys
      # We are obtaining the mapping in order to swap the field names while rendering(both successful and erroneous requests), instead of formatting the fields again.
      validatable_ticket_fields
      @name_mapping = ::Ticket::TicketsValidationHelper.name_mapping(@ticket_fields)
      # Should not allow any key value pair inside custom fields hash if no custom fields are available for accnt.
      custom_fields = @name_mapping.empty? ? [nil] : @name_mapping.values
      permitable_fields(custom_fields)
    end
  end
end
