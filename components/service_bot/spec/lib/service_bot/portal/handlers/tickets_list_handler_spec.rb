# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Portal::Handlers::TicketsListHandler, type: :unit do
  let(:ticket1) { instance_double('Ticket') }
  let(:ticket2) { instance_double('Ticket') }

  let(:template_params) do
    {
      message: "Here are your tickets",
      tickets: [ticket1, ticket2]
    }
  end

  subject(:handler) do
    described_class.new(:tickets_list, template_params)
  end

  describe '#items' do
    before do
      allow(handler).to receive(:items_payload).and_return([{ id: 1 }, { id: 2 }])
    end

    it 'includes the correct summary_text, type, and items' do
      content = handler.send(:content)

      expect(content[:summary_text]).to eq("Here are your tickets")
      expect(content[:type]).to eq("ticket")
      expect(content[:items]).to eq([{ id: 1 }, { id: 2 }])
    end
  end

  describe '#content_type' do
    it 'returns "ticket"' do
      expect(handler.send(:content_type)).to eq('ticket')
    end
  end

  describe '#items_payload' do
    it 'calls TicketBlueprint.render_as_hash with tickets and view' do
      expect(::Ticket::TicketBlueprint).to receive(:render_as_hash)
        .with([ticket1, ticket2], view: :va_portal_ticket_card)
        .and_return([{ id: 1 }, { id: 2 }])

      result = handler.send(:items_payload)
      expect(result).to eq([{ id: 1 }, { id: 2 }])
    end
  end
end
