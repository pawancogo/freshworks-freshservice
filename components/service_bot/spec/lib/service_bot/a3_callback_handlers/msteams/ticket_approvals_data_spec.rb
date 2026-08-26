# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Msteams::TicketApprovalsData, type: :unit do
  let(:host_class) do
    Class.new do
      include ServiceBot::A3CallbackHandlers::Msteams::TicketApprovalsData

      def initialize(response_body)
        @response_body = response_body
      end

      def parse_json_body(_body)
        @response_body
      end

      def system_action_annotation
        { response: { body: '{}' } }
      end
    end
  end

  it 'passes system_action_annotation response.body into parse_json_body for annotation_response_body_hash' do
    response_body = '{"output":{"result":{"tickets":[]}}}'
    received = {}
    host = Class.new do
      include ServiceBot::A3CallbackHandlers::Msteams::TicketApprovalsData

      def initialize(expected_response_body, received)
        @expected_response_body = expected_response_body
        @received = received
      end

      def parse_json_body(body)
        @received[:body] = body
        { parsed: true }.with_indifferent_access
      end

      def system_action_annotation
        { response: { body: @expected_response_body } }
      end
    end.new(response_body, received)

    expect(host.send(:annotation_response_body_hash)[:parsed]).to be true
    expect(received[:body]).to eq(response_body)
  end

  # Covers TicketApprovalsData#annotation_response_body_hash line 20 when safe-navigation yields nil (no :response body).
  it 'annotation_response_body_hash calls parse_json_body with nil when system_action_annotation has no response body' do
    host = Class.new do
      include ServiceBot::A3CallbackHandlers::Msteams::TicketApprovalsData

      attr_reader :parse_json_body_last_arg

      def parse_json_body(body)
        @parse_json_body_last_arg = body
        nil
      end

      def system_action_annotation
        { meta: { system_action_info: { id: 'x' } } }
      end
    end.new

    expect(host.send(:annotation_response_body_hash)).to be_nil
    expect(host.parse_json_body_last_arg).to be_nil
  end

  it 'extracts tickets from output.result.ticket and output.result.tickets' do
    body = { output: { result: { ticket: { id: 1, subject: 'A' } } } }.with_indifferent_access
    host = host_class.new(body)
    expect(host.send(:tickets).first[:subject]).to eq('A')

    body2 = { output: { result: { tickets: [{ id: 2, subject: 'B' }] } } }.with_indifferent_access
    host2 = host_class.new(body2)
    expect(host2.send(:tickets).first[:subject]).to eq('B')
  end

  it 'extracts approvals and normalizes hash keys' do
    body = { output: { result: { approvals: [{ id: '11', approvable_type: 'Helpdesk::Ticket' }] } } }.with_indifferent_access
    host = host_class.new(body)
    approvals = host.send(:get_approvals)

    expect(approvals.first[:id]).to eq('11')
    expect(approvals.first[:approvable_type]).to eq('Helpdesk::Ticket')
  end

  it 'builds ticket hash and requested item details for template' do
    body = {}.with_indifferent_access
    host = host_class.new(body)
    ticket = {
      id: 25,
      subject: 'VPN',
      status: { name: 'Open' },
      priority: { name: 'Medium' },
      due_by: '2026-04-27T12:00:00Z',
      requested_items: [{ name: 'Laptop', quantity: 1, cost: '1200' }]
    }.with_indifferent_access

    out = host.send(:ticket_hash_for_template, ticket)
    expect(out[:display_id]).to eq(25)
    expect(out[:show_requested_items]).to be true
    expect(out[:requested_items].first[:price]).to eq('1200')
  end

  it 'returns nil from requested_item_for_template when item is not a Hash' do
    host = host_class.new({}.with_indifferent_access)
    expect(host.send(:requested_item_for_template, 'not-a-hash')).to be_nil
  end

  it 'returns empty tickets when annotation body is not a Hash' do
    host = host_class.new('not-json')
    allow(host).to receive(:parse_json_body).and_return('not-json')
    expect(host.send(:tickets)).to eq([])
  end

  it 'falls back to Time.zone.now for blank/invalid due_by' do
    host = host_class.new({}.with_indifferent_access)
    now = Time.zone.now
    allow(Time.zone).to receive(:now).and_return(now)
    allow(Time.zone).to receive(:parse).and_raise(ArgumentError)

    expect(host.send(:parse_iso_time_for_ticket_card, nil)).to eq(now)
    expect(host.send(:parse_iso_time_for_ticket_card, 'invalid')).to eq(now)
  end

  describe 'with BaseIntent (real annotation + parse_json_body)' do
    let(:data_host_class) do
      Class.new(ServiceBot::A3CallbackHandlers::BaseIntent) do
        include ServiceBot::A3CallbackHandlers::Msteams::TicketApprovalsData
      end
    end

    before { @account.make_current }

    def data_host_for(annotation)
      data_host_class.new(
        params: {
          product_ticket_id: 'pt-1',
          intent_params: { messages: [{ action_annotations: [annotation] }] },
          metadata: { channel_context: { scope: 'DM' } }
        }.with_indifferent_access
      )
    end

    it 'parses annotation response body via parse_json_body (string body from annotation)' do
      body_hash = { output: { result: { tickets: [{ id: 9, subject: 'From JSON' }] } } }
      annotation = {
        meta: { system_action_info: { id: 'show_my_tickets' } },
        request: { body: {}.to_json },
        response: { body: body_hash.to_json }
      }
      host = data_host_for(annotation)
      expect(host.send(:annotation_response_body_hash)[:output][:result][:tickets].first[:subject]).to eq('From JSON')
    end

    # Exercises TicketApprovalsData line 20 with real BaseIntent#parse_json_body when annotation is absent.
    it 'annotation_response_body_hash delegates parse_json_body(nil) when no system_action annotation exists' do
      host = data_host_class.new(
        params: {
          product_ticket_id: 'pt-1',
          intent_params: { messages: [{ type: 'text', action_annotations: [] }] },
          metadata: { channel_context: { scope: 'DM' } }
        }.with_indifferent_access
      )
      expect(host.send(:annotation_response_body_hash)).to be_nil
    end

    it 'drops non-hash and blank ticket entries when normalizing tickets' do
      annotation = {
        meta: { system_action_info: { id: 'show_my_tickets' } },
        request: { body: {}.to_json },
        response: {
          body: {
            output: {
              result: {
                tickets: [
                  { id: 1, subject: 'Keep' },
                  'skip-string',
                  {},
                  nil
                ]
              }
            }
          }
        }
      }
      host = data_host_for(annotation)
      expect(host.send(:tickets).map { |t| t[:id] }).to eq([1])
    end

    it 'returns no approvals when parsed response body is not a Hash' do
      annotation = {
        meta: { system_action_info: { id: 'show_my_approvals' } },
        request: { body: {}.to_json },
        response: { body: [{ not: 'a hash object' }].to_json }
      }
      host = data_host_for(annotation)
      expect(host.send(:get_approvals)).to eq([])
    end

    it 'drops non-hash approval entries when normalizing approvals' do
      annotation = {
        meta: { system_action_info: { id: 'show_my_approvals' } },
        request: { body: {}.to_json },
        response: {
          body: {
            output: {
              result: {
                approvals: [
                  { id: 2, approvable_type: 'Helpdesk::Ticket' },
                  'skip',
                  {}
                ]
              }
            }
          }
        }
      }
      host = data_host_for(annotation)
      expect(host.send(:get_approvals).map { |a| a[:id] }).to eq([2])
    end
  end
end
