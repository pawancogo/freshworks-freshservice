# frozen_string_literal: true
require 'rails_helper'

RSpec.describe Ticket::IntelligentAssignWorker, type: :worker do
  include TicketHelper

  let(:ticket) do
    create_ticket
  end

  describe 'sidekiq options' do
    it { is_expected.to be_processed_in :ticket_bulk_actions }
  end

  describe '#perform' do
    let(:args) { {ticket_id: ticket.display_id} }

    it 'should call Ticket::SuggestAndAssignService' do
      expect(Ticket::SuggestAndAssignService).to receive(:new)
        .with(workspace: ticket.workspace, entity: ticket, options: {})
        .and_return(double(call: true))
      described_class.new.perform(args)
    end

    context 'when ticket is not found' do
      let(:args) { {ticket_id: 999999} }

      it 'returns early without raising error' do
        expect(Ticket::SuggestAndAssignService).not_to receive(:new)
        expect { described_class.new.perform(args) }.not_to raise_error
      end
    end

    context 'when service raises an error' do
      let(:args) { {ticket_id: ticket.display_id} }

      it 'logs the error and re-raises for Sidekiq retry' do
        allow(Ticket::SuggestAndAssignService).to receive(:new)
          .with(workspace: ticket.workspace, entity: ticket, options: {})
          .and_raise(StandardError, 'API Error')

        expect(IntelligentAssignment::Logger).to receive(:log_error).with(
          hash_including(
            exception: kind_of(StandardError),
            description: /Route-IQ assignment failed for ticket/,
            current_account_id: Account.current.id
          )
        )

        expect { described_class.new.perform(args) }.to raise_error(StandardError, 'API Error')
      end
    end
  end
end
