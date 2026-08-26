# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ActivitiesLog::Transformers::RequesterTimelineTransformer, type: :unit do
  let(:agent) { instance_double(User) }
  let(:args) { { agent: agent } }
  let(:page_token) { SecureRandom.hex(8) }
  let(:pagination_link_href) { "start_token=#{page_token}" }

  describe '#transform' do
    it 'returns an empty timeline when hypertrail data is blank' do
      response = { 'data' => [], 'links' => [] }

      result = described_class.new(response, args).transform

      expect(result).to eq(timeline: [])
    end

    it 'extracts start_token from links before returning empty timeline' do
      response = { 'data' => [], 'links' => [{ 'href' => pagination_link_href }] }
      transformer = described_class.new(response, args)

      expect(transformer).to receive(:extract_start_token).with(pagination_link_href).and_call_original

      result = transformer.transform

      expect(result).to eq(timeline: [])
    end

    it 'returns timeline entries and next_page_token when activities are present' do
      account = instance_double(Account, id: 1)
      ticket = instance_double(
        Helpdesk::Ticket,
        display_id: 10,
        workspace_id: 1
      )
      allow(Account).to receive(:current).and_return(account)
      allow(agent).to receive(:privilege?).with(:manage_tickets, ticket, options: { workspace_id: 1 }).and_return(true)
      allow(::Ticket::TicketBlueprint).to receive(:render_as_hash)
        .with(ticket, view: :requester_timeline)
        .and_return(display_id: 10, subject: 'Test ticket')

      relation = instance_double(ActiveRecord::Relation)
      allow(Helpdesk::Ticket).to receive(:where)
        .with(display_id: [10], account_id: 1)
        .and_return(relation)
      allow(relation).to receive(:includes).and_return(relation)
      allow(relation).to receive(:index_by).and_return(10 => ticket)

      response = {
        'data' => [
          {
            'action' => 'ticket_create',
            'timestamp' => '1710000000000',
            'content' => { 'properties' => { 'display_id' => 10 } }
          }
        ],
        'links' => [{ 'href' => pagination_link_href }]
      }

      result = described_class.new(response, args).transform

      expect(result[:timeline].size).to eq(1)
      expect(result[:timeline].first[:event_type]).to eq('ticket_create')
      expect(result[:timeline].first[:event_data][:has_access]).to be(true)
      expect(result[:next_page_token]).to eq(page_token)
    end
  end
end
