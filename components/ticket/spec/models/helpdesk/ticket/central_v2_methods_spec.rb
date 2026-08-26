# frozen_string_literal: true
# Unit: central_v2_methods.rb 271, 281 — no DB, Ticket.new + hash only
require_relative '../../../spec_helper'

RSpec.describe Helpdesk::Ticket, type: :model do
  describe 'parse_model_changes association_direction' do
    let(:ticket) { Helpdesk::Ticket.new }

    it 'adds association_direction to payload for minor_ticket_properties when present' do
      changes = {
        operation: 'create',
        minor_ticket_properties: { id: 1, name: 'Child', human_display_id: '1' },
        association_direction: 'parent_added_to_child'
      }
      ticket.send(:parse_model_changes, changes)
      expect(changes[:attached][:association_direction]).to eq('parent_added_to_child')
      expect(changes[:attached_association].first[:association_direction]).to eq('parent_added_to_child')
    end

    it 'adds association_direction to payload for major_ticket_properties when present' do
      changes = {
        operation: 'create',
        major_ticket_properties: { id: 2, name: 'Parent', human_display_id: '2' },
        association_direction: 'parent_added_to_child'
      }
      ticket.send(:parse_model_changes, changes)
      expect(changes[:attached][:association_direction]).to eq('parent_added_to_child')
      expect(changes[:attached_association].first[:association_direction]).to eq('parent_added_to_child')
    end
  end
end
