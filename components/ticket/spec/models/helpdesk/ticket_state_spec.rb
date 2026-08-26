# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Helpdesk::TicketState, type: :model do
  describe '#set_avg_agent_response_time_by_bhrs' do
    it 'assigns avg_agent_response_time_by_bhrs from the agent public notes aggregate' do
      ticket_state = described_class.new
      tickets = instance_double(Helpdesk::Ticket)
      notes_relation = double('notes')
      visible_relation = double('visible')
      agent_public_relation = double('agent_public_responses')
      selected_relation = double('selected')

      allow_any_instance_of(Account).to receive(:itsm_ticket_xla_policy?).and_return(true)
      allow(ticket_state).to receive(:tickets).and_return(tickets)
      allow(tickets).to receive(:notes).and_return(notes_relation)
      allow(notes_relation).to receive(:visible).and_return(visible_relation)
      allow(visible_relation).to receive(:agent_public_responses).and_return(agent_public_relation)
      allow(agent_public_relation).to receive(:select).with(
        match(/avg\(helpdesk_schema_less_notes\.int_nc04\).*avg_agent_resp_bhrs/m)
      ).and_return(selected_relation)
      allow(selected_relation).to receive(:first).and_return(
        Struct.new(:avg_agent_resp_bhrs).new(12.5)
      )

      ticket_state.set_avg_agent_response_time_by_bhrs
      expect(ticket_state.avg_agent_response_time_by_bhrs).to eq(12.5)
    end

    it 'sets avg_agent_response_time_by_bhrs to nil when the aggregate row is missing' do
      ticket_state = described_class.new
      tickets = instance_double(Helpdesk::Ticket)
      notes_relation = double('notes')
      visible_relation = double('visible')
      agent_public_relation = double('agent_public_responses')
      selected_relation = double('selected')
      allow_any_instance_of(Account).to receive(:itsm_ticket_xla_policy?).and_return(true)

      allow(ticket_state).to receive(:tickets).and_return(tickets)
      allow(tickets).to receive(:notes).and_return(notes_relation)
      allow(notes_relation).to receive(:visible).and_return(visible_relation)
      allow(visible_relation).to receive(:agent_public_responses).and_return(agent_public_relation)
      allow(agent_public_relation).to receive(:select).and_return(selected_relation)
      allow(selected_relation).to receive(:first).and_return(nil)

      ticket_state.set_avg_agent_response_time_by_bhrs
      expect(ticket_state.avg_agent_response_time_by_bhrs).to be_nil
    end
  end
end
