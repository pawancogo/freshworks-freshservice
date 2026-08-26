# frozen_string_literal: true

require 'rails_helper'
require_relative '../../../../../../helpers/a3_static_action_params_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Portal::StaticActions::Concerns::TicketConcern, type: :unit do
  include A3StaticActionParamsHelper

  let(:test_class) do
    Class.new(ServiceBot::A3CallbackHandlers::Portal::StaticActions::Base) do
      include ServiceBot::A3CallbackHandlers::Portal::StaticActions::Concerns::TicketConcern

      def tickets_found_text
        'Found tickets'
      end

      def no_tickets_text
        'No tickets found'
      end
    end
  end

  describe '#tickets' do
    context 'when system_action_annotation has ticket data' do
      it 'returns an array of indifferent-access hashes' do
        params = params_with_tickets([sample_ticket_data, sample_ticket_data(id: 102)])
        intent = test_class.new(params: params)

        tickets = intent.send(:tickets)

        expect(tickets.length).to eq(2)
        expect(tickets.first).to be_a(ActiveSupport::HashWithIndifferentAccess)
        expect(tickets.first[:id]).to eq(101)
      end
    end

    context 'when response body has a single ticket hash' do
      it 'returns a single ticket from the ticket payload' do
        params = params_with_specific_ticket_hash(sample_ticket_data)
        intent = test_class.new(params: params)

        tickets = intent.send(:tickets)

        expect(tickets.length).to eq(1)
        expect(tickets.first[:id]).to eq(101)
      end
    end

    context 'when response body is a JSON string' do
      it 'parses the string and returns tickets with status name' do
        params = params_with_tickets_json_string([sample_ticket_data])
        intent = test_class.new(params: params)

        tickets = intent.send(:tickets)

        expect(tickets.length).to eq(1)
        expect(tickets.first[:status]).to eq('id' => 2, 'name' => 'Open')
      end
    end

    context 'when system_action_annotation has empty body' do
      it 'returns an empty array' do
        params = params_without_tickets
        intent = test_class.new(params: params)

        expect(intent.send(:tickets)).to eq([])
      end
    end

    context 'when system_action_annotation is nil' do
      it 'returns an empty array' do
        params = params_with_no_annotations
        intent = test_class.new(params: params)

        expect(intent.send(:tickets)).to eq([])
      end
    end

    context 'when response body contains non-hash elements' do
      it 'filters out non-hash values' do
        mixed_body = [sample_ticket_data, 'not-a-hash', nil, 42]
        params = params_with_tickets(mixed_body)
        intent = test_class.new(params: params)

        tickets = intent.send(:tickets)

        expect(tickets.length).to eq(1)
        expect(tickets.first[:id]).to eq(101)
      end

      it 'returns empty array when body contains only non-hash elements' do
        non_hash_body = ['string', nil, 42, []]
        params = params_with_tickets(non_hash_body)
        intent = test_class.new(params: params)

        tickets = intent.send(:tickets)

        expect(tickets).to eq([])
      end
    end

    context 'when response body contains an empty ticket hash' do
      it 'filters out the empty hash and returns an empty array' do
        params = params_with_specific_ticket_hash({})
        intent = test_class.new(params: params)

        expect(intent.send(:tickets)).to eq([])
      end
    end

    context 'when response body contains a null ticket value' do
      it 'returns an empty array' do
        params = params_with_specific_ticket_hash(nil)
        intent = test_class.new(params: params)

        expect(intent.send(:tickets)).to eq([])
      end
    end
  end

  describe '#ticket_items' do
    it 'transforms each ticket into the expected structure' do
      params = params_with_tickets([sample_ticket_data])
      intent = test_class.new(params: params)

      items = intent.send(:ticket_items)

      expect(items.length).to eq(1)
      expect(items.first).to include(
        id: 101,
        display_id: 101,
        human_display_id: '#SR-101',
        title: 'VPN not working',
        status: 'Open',
        status_id: 2,
        assigned_to: 'Agent Smith',
        type: 'Incident',
        url: '/tickets/101',
        icon_url: '/icons/incident.png',
        priority: 'Low',
        due_by: '2026-03-20'
      )
    end

    it 'returns empty array when no tickets' do
      params = params_without_tickets
      intent = test_class.new(params: params)

      expect(intent.send(:ticket_items)).to eq([])
    end
  end

  describe '#transform_ticket' do
    it 'maps all ticket fields correctly' do
      params = params_with_tickets([sample_ticket_data])
      intent = test_class.new(params: params)
      ticket = intent.send(:tickets).first

      result = intent.send(:transform_ticket, ticket)

      expect(result[:id]).to eq(101)
      expect(result[:display_id]).to eq(101)
      expect(result[:human_display_id]).to eq('#SR-101')
      expect(result[:title]).to eq('VPN not working')
      expect(result[:status]).to eq('Open')
      expect(result[:created_on]).to eq('2026-03-20')
      expect(result[:status_id]).to eq(2)
      expect(result[:assigned_to]).to eq('Agent Smith')
      expect(result[:type]).to eq('Incident')
      expect(result[:url]).to eq('/tickets/101')
      expect(result[:icon_url]).to eq('/icons/incident.png')
      expect(result[:priority]).to eq('Low')
      expect(result[:due_by]).to eq('2026-03-20')
    end

    context 'when responder name is missing' do
      it 'falls back to the no_agent_label translation' do
        ticket_without_responder = sample_ticket_data(responder: { name: nil })
        params = params_with_tickets([ticket_without_responder])
        intent = test_class.new(params: params)
        ticket = intent.send(:tickets).first

        result = intent.send(:transform_ticket, ticket)

        expect(result[:assigned_to]).to eq(I18n.t('admin.skills.index.no_agent_label'))
      end
    end

    context 'when responder key is absent' do
      it 'falls back to the no_agent_label translation' do
        ticket_data = sample_ticket_data.except(:responder)
        params = params_with_tickets([ticket_data])
        intent = test_class.new(params: params)
        ticket = intent.send(:tickets).first

        result = intent.send(:transform_ticket, ticket)

        expect(result[:assigned_to]).to eq(I18n.t('admin.skills.index.no_agent_label'))
      end
    end
  end

  describe '#summary_text' do
    context 'when tickets are present' do
      it 'returns tickets_found_text' do
        params = params_with_tickets([sample_ticket_data])
        intent = test_class.new(params: params)

        expect(intent.send(:summary_text)).to eq('Found tickets')
      end
    end

    context 'when tickets are empty' do
      it 'returns no_tickets_text' do
        params = params_without_tickets
        intent = test_class.new(params: params)

        expect(intent.send(:summary_text)).to eq('No tickets found')
      end
    end
  end

  describe '#mime_type' do
    context 'when tickets are present' do
      it 'returns card/tickets' do
        params = params_with_tickets([sample_ticket_data])
        intent = test_class.new(params: params)

        expect(intent.send(:mime_type)).to eq('card/tickets')
      end
    end

    context 'when tickets are empty' do
      it 'returns text/md' do
        params = params_without_tickets
        intent = test_class.new(params: params)

        expect(intent.send(:mime_type)).to eq('text/md')
      end
    end
  end

  describe '#build_content' do
    context 'when tickets are present' do
      it 'returns content with type ticket and populated items' do
        params = params_with_tickets([sample_ticket_data])
        intent = test_class.new(params: params)

        content = intent.send(:build_content)

        expect(content[:summary_text]).to eq('Found tickets')
        expect(content[:type]).to eq('ticket')
        expect(content[:items].length).to eq(1)
        expect(content[:items].first[:title]).to eq('VPN not working')
      end
    end

    context 'when tickets are empty' do
      it 'returns content with type message and empty items' do
        params = params_without_tickets
        intent = test_class.new(params: params)

        content = intent.send(:build_content)

        expect(content[:summary_text]).to eq('No tickets found')
        expect(content[:type]).to eq('message')
        expect(content[:items]).to eq([])
      end
    end
  end
end
