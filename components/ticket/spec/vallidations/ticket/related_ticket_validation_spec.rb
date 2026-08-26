# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Ticket::RelatedTicketValidation, type: :unit do
  describe '#ticket_id_required_for_action?' do
    context 'when itsm_parent_association flag is ON' do
      before do
        allow(Account).to receive(:current).and_return(double('Account', itsm_parent_association?: true))
      end

      it 'requires ticket_id for associate_parent_ticket action' do
        validation = Ticket::RelatedTicketValidation.new({ id: '1', action: 'associate_parent_ticket' }, nil, true)
        expect(validation.valid?).to be false
        expect(validation.errors[:ticket_id]).to be_present
      end

      it 'requires ticket_id for remove_minor_ticket action' do
        validation = Ticket::RelatedTicketValidation.new({ id: '1', action: 'remove_minor_ticket' }, nil, true)
        expect(validation.valid?).to be false
        expect(validation.errors[:ticket_id]).to be_present
      end
    end
  end

  describe '#search_term_required_for_action?' do
    context 'when itsm_parent_association flag is ON' do
      before do
        allow(Account).to receive(:current).and_return(double('Account', itsm_parent_association?: true))
      end

      it 'validates search_term for suggest_parent_tickets action when too short' do
        validation = Ticket::RelatedTicketValidation.new({ id: '1', action: 'suggest_parent_tickets', search_term: 'x' }, nil, true)
        expect(validation.valid?).to be false
        expect(validation.errors[:search_term]).to be_present
      end
    end
  end
end
