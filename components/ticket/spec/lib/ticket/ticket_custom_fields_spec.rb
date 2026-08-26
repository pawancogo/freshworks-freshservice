# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Helpdesk::Ticket, type: :model do
  describe '#active_custom_fields_values' do
    let(:workspace) { instance_double(Workspace) }
    let(:ticket) { Helpdesk::Ticket.allocate }

    before do
      allow(ticket).to receive(:workspace).and_return(workspace)
    end

    it 'omits custom fields that are archived in the current workspace' do
      data = { 'keep_cf' => 'a', 'drop_cf' => 'b' }
      archived = { 'drop_cf' => true }
      allow(ticket).to receive(:all_custom_fields_values).with(nil).and_return(data)
      allow(workspace).to receive(:memoized_archived_ticket_fields).and_return(archived)

      expect(ticket.active_custom_fields_values).to eq({ 'keep_cf' => 'a' })
    end

    it 'retains custom ticket fields that are not archived in the current workspace' do
      data = { 'shared_cf_name' => 'preserved' }
      allow(ticket).to receive(:all_custom_fields_values).with(nil).and_return(data)
      allow(workspace).to receive(:memoized_archived_ticket_fields).and_return({})

      expect(ticket.active_custom_fields_values).to eq({ 'shared_cf_name' => 'preserved' })
    end
  end
end
