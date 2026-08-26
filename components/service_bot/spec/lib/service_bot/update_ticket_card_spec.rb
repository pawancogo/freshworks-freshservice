# frozen_string_literal: true

require 'spec_helper'
require_relative './update_ticket_card_helper'

RSpec.describe ServiceBot::UpdateTicketCard do
  include TicketHelper
  include UpdateTicketCardHelper

  context 'Update ticket card' do
    it 'post message to channel for service request ' do
      allow_any_instance_of(VirtualAgent::FreshchannelProxy).to receive(:call).and_return(proxy_obj)
      allow_any_instance_of(VirtualAgent::App::Msteams).to receive(:channel_id).and_return(1234)
      @agent.make_current
      ticket = create_ticket(ticket_type: 'Service Request')
      update_ticket_card = ServiceBot::UpdateTicketCard.new(ticket: ticket, reply_to_id: 1234)
      payload = update_ticket_card.send(:ticket_card_payload)
      expect_any_instance_of(ServiceBot::Actions::V1::PostMessage).to receive(:call).once
      update_ticket_card.call
      ticket_values = payload.dig(:override, :MS_TEAMS, :values)
      expect(ticket_values).to eq(si_output_payload(ticket))
    end

    it 'post message to channel for incident ' do
      allow_any_instance_of(VirtualAgent::FreshchannelProxy).to receive(:call).and_return(proxy_obj)
      allow_any_instance_of(VirtualAgent::App::Msteams).to receive(:channel_id).and_return(1234)
      @agent.make_current
      ticket = create_ticket(ticket_type: 'Incident')
      update_ticket_card = ServiceBot::UpdateTicketCard.new(ticket: ticket, reply_to_id: 1234)
      payload = update_ticket_card.send(:ticket_card_payload)
      expect_any_instance_of(ServiceBot::Actions::V1::PostMessage).to receive(:call).once
      update_ticket_card.call
      ticket_values = payload.dig(:override, :MS_TEAMS, :values)
      expect(ticket_values).to eq(incident_output(ticket))
    end
  end

  def proxy_obj
    Faraday::Response.new(status: 200, body: {})
  end
end
