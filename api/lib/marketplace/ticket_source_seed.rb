# frozen_string_literal: true

module Marketplace
  module TicketSourceSeed
    def seed_ticket_source(source)
      return if Account.current.ticket_sources.find_by(value: source)

      ticket_source = Account.current.ticket_sources.new({ value: source , default: false, field_type: Itil::FieldChoice::FIELD_TYPE[:ticket_source] })
      ticket_source.save!
    end
  end
end
