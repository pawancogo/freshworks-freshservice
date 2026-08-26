# frozen_string_literal: true
module Freddy
  class TicketFieldSuggesterFieldsIterator
    def initialize(params:)
      @predicted_fields = params[:predicted_fields]
      @ticket = params[:ticket]
    end

    def call
      @predicted_fields.each_with_object({}) do |predicted_field, output|
        field_name = predicted_field[:name]
        value = Freddy::TicketFieldSuggesterFieldParser.new(params: { ticket: @ticket, predicted_field: predicted_field }).value
        output[field_name] = value.to_s if value.present?
      end
    end
  end
end
