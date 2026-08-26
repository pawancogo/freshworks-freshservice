# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Ticket::RelatedTicketDelegator, type: :unit do
  def build_item_double(display_id: 1, workspace: nil, visible: true, major_ticket: false, minor_ticket: false)
    double(
      'Ticket',
      display_id: display_id,
      workspace: workspace || double('Workspace'),
      visible?: visible,
      major_ticket?: major_ticket,
      minor_ticket?: minor_ticket
    )
  end

  def stub_association_scoper_to_find(ticket_or_nil)
    ar_scope = double('ar_scope')
    allow(ar_scope).to receive(:visible).and_return(ar_scope)
    allow(ar_scope).to receive(:find_by).and_return(ticket_or_nil)
    scoper = double('scoper', call_active_record_scope: ar_scope)
    allow(WorkspaceStrategies::Scoper::AssociationScoper).to receive(:new).and_return(scoper)
  end

  describe '#check_parent_ticket' do
    context 'for associate_parent_ticket action' do
      it 'adds :not_for_major_ticket error when ticket is already a parent' do
        parent = build_item_double(display_id: 100, major_ticket: true)
        delegator = Ticket::RelatedTicketDelegator.new(parent, { action: 'associate_parent_ticket', id: '100' })
        delegator.valid?
        expect(delegator.errors.details[:parent_ticket]).to include(hash_including(error: :not_for_major_ticket))
      end

      it 'adds :ticket_already_has_parent error when ticket is already a child' do
        child = build_item_double(display_id: 101, minor_ticket: true)
        delegator = Ticket::RelatedTicketDelegator.new(child, { action: 'associate_parent_ticket', id: '101' })
        delegator.valid?
        expect(delegator.errors.details[:parent_ticket]).to include(hash_including(error: :ticket_already_has_parent))
      end
    end

    context 'for suggest_parent_tickets action' do
      it 'adds :not_for_major_ticket error when ticket is already a parent' do
        parent = build_item_double(display_id: 100, major_ticket: true)
        delegator = Ticket::RelatedTicketDelegator.new(parent, { action: 'suggest_parent_tickets', id: '100' })
        delegator.valid?
        expect(delegator.errors.details[:parent_ticket]).to include(hash_including(error: :not_for_major_ticket))
      end

      it 'adds :ticket_already_has_parent error when ticket is already a child' do
        child = build_item_double(display_id: 101, minor_ticket: true)
        delegator = Ticket::RelatedTicketDelegator.new(child, { action: 'suggest_parent_tickets', id: '101' })
        delegator.valid?
        expect(delegator.errors.details[:parent_ticket]).to include(hash_including(error: :ticket_already_has_parent))
      end
    end
  end

  describe '#validate_ticket' do
    context 'for associate_parent_ticket action' do
      it 'adds :no_ticket when ticket does not exist' do
        orphan = build_item_double(display_id: 1)
        stub_association_scoper_to_find(nil)

        delegator = Ticket::RelatedTicketDelegator.new(orphan, { action: 'associate_parent_ticket', id: '1', ticket_id: 999_999 })
        delegator.valid?
        expect(delegator.errors.details[:assoc_ticket]).to include(error: :no_ticket)
      end

      it 'does not add error when selected ticket is already a parent (major ticket)' do
        orphan = build_item_double(display_id: 1)
        parent_ticket = double('Ticket', display_id: 2, major_ticket?: true, minor_ticket?: false)
        stub_association_scoper_to_find(parent_ticket)
        allow(User).to receive(:current).and_return(nil)

        delegator = Ticket::RelatedTicketDelegator.new(orphan, { action: 'associate_parent_ticket', id: '1', ticket_id: 2 })
        expect(delegator).to be_valid
      end

      it 'adds :ticket_already_has_parent when selected ticket (that will become parent) already has parent' do
        orphan = build_item_double(display_id: 1)
        child_ticket = double('Ticket', display_id: 2, minor_ticket?: true)
        stub_association_scoper_to_find(child_ticket)
        allow(User).to receive(:current).and_return(nil)

        delegator = Ticket::RelatedTicketDelegator.new(orphan, { action: 'associate_parent_ticket', id: '1', ticket_id: 2 })
        delegator.valid?
        expect(delegator.errors.details[:assoc_ticket]).to include(hash_including(error: :ticket_already_has_parent))
      end

      it 'adds :cannot_associate_with_self when target ticket is the same as source' do
        orphan = build_item_double(display_id: 1)
        same_ticket = double('Ticket', display_id: 1, minor_ticket?: false)
        stub_association_scoper_to_find(same_ticket)
        allow(User).to receive(:current).and_return(nil)

        delegator = Ticket::RelatedTicketDelegator.new(orphan, { action: 'associate_parent_ticket', id: '1', ticket_id: 1 })
        delegator.valid?
        expect(delegator.errors.details[:assoc_ticket]).to include(hash_including(error: :cannot_associate_with_self))
      end
    end
  end

  describe '#validate_assoc_ticket' do
    it 'sets assoc_ticket (not assoc_tickets) for associate_parent_ticket action' do
      orphan = build_item_double(display_id: 1)
      target_ticket = double('Ticket', display_id: 2, minor_ticket?: false)
      stub_association_scoper_to_find(target_ticket)
      allow(User).to receive(:current).and_return(nil)

      delegator = Ticket::RelatedTicketDelegator.new(orphan, { action: 'associate_parent_ticket', id: '1', ticket_id: 2 })
      delegator.valid?
      expect(delegator.assoc_ticket).to be_present
      expect(delegator.assoc_tickets).to be_nil
    end
  end
end
