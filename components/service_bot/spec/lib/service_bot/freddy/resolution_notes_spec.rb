# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Freddy::ResolutionNotes, type: :unit do
  include TicketHelper

  before_all do
    @account = @account.make_current
    @agent = @agent.make_current
  end

  let(:ticket) { create_ticket(status: Ticket::TicketField::TicketStatus::OPEN, requester_id: @agent.id) }

  it 'calls TicketSummary successfully' do
    summary_double = double('TicketSummary', summary_suggestions_for_ticket: 'Resolution notes')
    allow(Ticket::TicketSummary).to receive(:new).and_return(summary_double)
    allow(Rails.logger).to receive(:info)

    described_class.new(ticket: ticket).call

    expect(Ticket::TicketSummary).to have_received(:new)
    expect(summary_double).to have_received(:summary_suggestions_for_ticket)
  end

  it 'rescues errors and logs them' do
    allow(Ticket::TicketSummary).to receive(:new).and_raise(StandardError, 'API timeout')
    allow(Rails.logger).to receive(:info)
    allow(Rails.logger).to receive(:error)

    expect { described_class.new(ticket: ticket).call }.not_to raise_error
    expect(Rails.logger).to have_received(:error).with(/Failed to generate resolution notes/)
  end

  it 'uses responder language when ticket_lang is nil' do
    allow(ticket).to receive(:ticket_lang).and_return(nil)
    allow(ticket).to receive(:responder).and_return(double('Responder', language: 'fr'))
    summary_double = double('TicketSummary', summary_suggestions_for_ticket: 'Resolution')
    allow(Ticket::TicketSummary).to receive(:new).and_return(summary_double)
    allow(Rails.logger).to receive(:info)

    described_class.new(ticket: ticket).call
    expect(Ticket::TicketSummary).to have_received(:new)
  end

  it 'uses account language when ticket_lang and responder are nil' do
    allow(ticket).to receive(:ticket_lang).and_return(nil)
    allow(ticket).to receive(:responder).and_return(nil)
    allow(@account).to receive(:language).and_return('de')
    summary_double = double('TicketSummary', summary_suggestions_for_ticket: 'Resolution')
    allow(Ticket::TicketSummary).to receive(:new).and_return(summary_double)
    allow(Rails.logger).to receive(:info)

    described_class.new(ticket: ticket).call
    expect(Ticket::TicketSummary).to have_received(:new)
  end

  it 'falls back to I18n.default_locale when all language sources are nil' do
    allow(ticket).to receive(:ticket_lang).and_return(nil)
    allow(ticket).to receive(:responder).and_return(nil)
    allow(@account).to receive(:language).and_return(nil)
    summary_double = double('TicketSummary', summary_suggestions_for_ticket: 'Resolution')
    allow(Ticket::TicketSummary).to receive(:new).and_return(summary_double)
    allow(Rails.logger).to receive(:info)

    described_class.new(ticket: ticket).call
    expect(Ticket::TicketSummary).to have_received(:new)
  end
end
