# frozen_string_literal: true
module Freddy
  class TicketFieldSuggesterHandler
    def initialize(params:)
      @params = params
    end

    def call
      update_ticket_field_suggestions
    end

    private

    def update_ticket_field_suggestions
      ticket.update(ml_tfs_attributes: { show_predicted: true, fields: parsed_default_fields, custom_fields: parsed_custom_fields })
    end

    def account
      @_account ||= Account.find(@params[:account_id]).make_current
    end

    def ticket
      @ticket ||= account.tickets.find(@params[:ticket_id])
    end

    def parsed_default_fields
      Freddy::TicketFieldSuggesterFieldsIterator.new(params: { ticket: ticket, predicted_fields: default_fields }).call
    end

    def parsed_custom_fields
      return [] unless Account.current.mee_tfs_custom_fields?
      Freddy::TicketFieldSuggesterFieldsIterator.new(params: { ticket: ticket, predicted_fields: custom_fields }).call
    end

    def default_fields
      @params[:default_fields].each_with_object([]) do |field, output|
        output.push(field.merge(actual_name:  field[:name]))
      end
    end

    def custom_fields
      @params[:custom_fields].each_with_object([]) do |field, output|
        output.push(field.merge(actual_name:  "#{field[:name]}_#{@params[:account_id]}"))
      end
    end
  end
end
