# frozen_string_literal: true
require 'rails_helper'

RSpec.describe Ticket::IntelligentAssignBulkWorker, type: :worker do
  include TicketHelper

  let(:ticket1) { create_ticket }
  let(:ticket2) { create_ticket }
  let(:ticket_ids) { [ticket1.display_id, ticket2.display_id] }

  describe 'sidekiq options' do
    it { is_expected.to be_processed_in :ticket_bulk_actions }
  end

  describe '#perform' do
    let(:args) { { ticket_ids: ticket_ids } }

    it 'calls Ticket::SuggestAndAssignService for each ticket sequentially' do
      service_double1 = double(call: true)
      service_double2 = double(call: true)

      expect(Ticket::SuggestAndAssignService).to receive(:new)
                                                   .with(workspace: ticket1.workspace, entity: ticket1)
                                                   .and_return(service_double1)
                                                   .ordered
      expect(service_double1).to receive(:call).ordered

      expect(Ticket::SuggestAndAssignService).to receive(:new)
                                                   .with(workspace: ticket2.workspace, entity: ticket2)
                                                   .and_return(service_double2)
                                                   .ordered
      expect(service_double2).to receive(:call).ordered

      described_class.new.perform(args)
    end

    context 'when a ticket is not found' do
      let(:args) { { ticket_ids: [ticket1.display_id, 999999, ticket2.display_id] } }

      it 'continues processing remaining tickets' do
        expect(Ticket::SuggestAndAssignService).to receive(:new)
                                                     .with(workspace: ticket1.workspace, entity: ticket1)
                                                     .and_return(double(call: true))

        expect(Ticket::SuggestAndAssignService).to receive(:new)
                                                     .with(workspace: ticket2.workspace, entity: ticket2)
                                                     .and_return(double(call: true))

        described_class.new.perform(args)
      end
    end

    context 'when service raises an error' do
      let(:args) { { ticket_ids: ticket_ids } }

      it 'logs error, enqueues fallback worker, and continues processing remaining tickets' do
        # Setup mocks for both tickets before expectations
        service_double2 = double(call: true)

        allow(Ticket::SuggestAndAssignService).to receive(:new)
                                                    .with(workspace: ticket1.workspace, entity: ticket1)
                                                    .and_raise(StandardError, 'API Error')

        allow(Ticket::SuggestAndAssignService).to receive(:new)
                                                    .with(workspace: ticket2.workspace, entity: ticket2)
                                                    .and_return(service_double2)

        expect(IntelligentAssignment::Logger).to receive(:log_error).with(
          hash_including(
            exception: kind_of(StandardError),
            description: /Route-IQ bulk assignment failed for ticket/,
            current_account_id: Account.current.id
          )
        )

        # Should enqueue individual worker as fallback
        expect(SidekiqWorker).to receive(:enqueue)
                                   .with(Ticket::IntelligentAssignWorker, ticket_id: ticket1.display_id)

        described_class.new.perform(args)
      end
    end

    context 'when ticket_ids is blank' do
      context 'with empty array' do
        let(:args) { { ticket_ids: [] } }

        it 'does not process any tickets' do
          expect(Ticket::SuggestAndAssignService).not_to receive(:new)
          described_class.new.perform(args)
        end
      end

      context 'with nil' do
        let(:args) { { ticket_ids: nil } }

        it 'does not process any tickets' do
          expect(Ticket::SuggestAndAssignService).not_to receive(:new)
          described_class.new.perform(args)
        end
      end
    end
  end
end
