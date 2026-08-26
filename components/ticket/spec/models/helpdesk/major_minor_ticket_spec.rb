# frozen_string_literal: true
# Unit: major_minor_ticket.rb 67, 102, 111 — no DB, new instance + doubles only
require_relative '../../spec_helper'

RSpec.describe Helpdesk::MajorMinorTicket, type: :model do
  describe 'collect_model_changes (line 67: association_direction)' do
    it 'sets association_direction on central_changes when association_direction is present' do
      assoc = Helpdesk::MajorMinorTicket.new(account_id: 1, major_ticket_id: 1, minor_ticket_id: 2)
      assoc.association_direction = :parent_added_to_child
      minor_double = double('Ticket', display_id: 2, subject: 'Minor', human_display_id: '2')
      major_double = double('Ticket', display_id: 1, subject: 'Major', human_display_id: '1')
      allow(assoc).to receive(:minor_ticket).and_return(minor_double)
      allow(assoc).to receive(:major_ticket).and_return(major_double)

      assoc.send(:collect_model_changes)

      expect(assoc.instance_variable_get(:@central_changes)[:association_direction]).to eq(:parent_added_to_child)
    end
  end

  describe 'push_to_central_v2 (association_direction in model_changes)' do
    it 'passes association_direction in model_changes to major and minor ticket' do
      assoc = Helpdesk::MajorMinorTicket.new(account_id: 1, major_ticket_id: 1, minor_ticket_id: 2)
      assoc.association_direction = :parent_added_to_child
      assoc.instance_variable_set(:@central_changes,
        { major_ticket_properties: { id: 1, name: 'Major', human_display_id: '1' },
          minor_ticket_properties: { id: 2, name: 'Minor', human_display_id: '2' },
          association_direction: :parent_added_to_child })

      major_ticket_double = double('Ticket')
      minor_ticket_double = double('Ticket')
      major_params = { central_changes: {}, event_info: {}, central_properties: { id: 1 }, central_operation: :update, payload_type: 'ticket_update' }
      minor_params = { central_changes: {}, event_info: {}, central_properties: { id: 2 }, central_operation: :update, payload_type: 'ticket_update' }
      allow(assoc).to receive(:major_ticket).and_return(major_ticket_double)
      allow(assoc).to receive(:minor_ticket).and_return(minor_ticket_double)
      allow(major_ticket_double).to receive(:collect_properties_v2).and_return(major_params)
      allow(minor_ticket_double).to receive(:collect_properties_v2).and_return(minor_params)
      allow(assoc).to receive(:transaction_include_any_action?).with([:create]).and_return(true)
      allow(assoc).to receive(:generate_event_id)
      allow(LoadBalancedSidekiqWorker).to receive(:enqueue).with(FreshPipe, anything)

      assoc.send(:push_to_central_v2)

      expect(major_params[:central_changes][:model_changes]).to include(operation: :create, association_direction: :parent_added_to_child)
      expect(minor_params[:central_changes][:model_changes]).to include(operation: :create, association_direction: :parent_added_to_child)
    end
  end
end
