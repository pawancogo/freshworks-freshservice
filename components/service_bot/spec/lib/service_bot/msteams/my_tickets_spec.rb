# frozen_string_literal: true
require 'spec_helper'
require_relative './requested_tickets_expected_payload_helper.rb'

RSpec.describe ServiceBot::Msteams::MyTickets do
  include TicketHelper
  include ServiceBot::Helpers::AccountDomainHelper
  include RequestedTicketsExpectedPayloadHelper
  include RolesHelper

  before_all do
    @account.main_portal_from_cache.make_current
    manage_user_role = create_role(name: Faker::Name.name, privilege_list: %w(manage_tickets reply_ticket view_admin create_changes edit_changes))
    @agent = add_test_agent(@account, role: manage_user_role.id)
  end

  def payload(status:)
    {
      message: {
        content: {
          payLoad: {
            'replyToId': '1668067744932',
            'action': 'agent_show_requested_tickets',
            'status': status
          }
        }
      }
    }
  end

  before do
    allow_any_instance_of(VirtualAgent::FreshconnectProxy).to receive(:call).and_return(proxy_obj)
  end

  describe '#requested_tickets' do
    context 'when requested tickets are not present' do
      it 'returns no tickets are present template' do
        @agent.make_current
        @account.tickets.destroy_all
        requested_items = ServiceBot::Msteams::MyTickets.new(params: payload(status: 'closed'), status: :closed, scope: :resolved_and_closed_tickets)
        expect(requested_items.send(:payload)).to eq(expected_payload(params: { response_type: :tickets_not_found_response }))
      end
    end

    context 'when requested tickets are present' do
      context 'returns all unresolved tickets when status is open' do
        it 'does not contain year in date time field for tickets of current year' do
          @agent.make_current
          @account.tickets.destroy_all
          sr_ticket = create_ticket(ticket_type: 'Service Request', requester_id: User.current.id)
          incident = create_ticket(requester_id: User.current.id)
          requested_items = ServiceBot::Msteams::MyTickets.new(params: payload(status: 'open'), status: :open, scope: :unresolved)
          expect(requested_items.send(:payload)).to eq(expected_payload(params: { response_type: :unresolved_tickets_response, ticket1: incident, ticket2: sr_ticket }))
        end

        it 'contains year in date time field for tickets of any year other than current year' do
          @agent.make_current
          @account.tickets.destroy_all
          sr_ticket = create_ticket(ticket_type: 'Service Request', requester_id: User.current.id, created_at: DateTime.now.prev_year(2), description: '')
          requested_items = ServiceBot::Msteams::MyTickets.new(params: payload(status: 'open'), status: :open, scope: :unresolved)
          expect(requested_items.send(:payload)).to eq(expected_payload(params: { response_type: :unresolved_tickets_response_without_description, ticket: sr_ticket }))
        end
      end

      it 'returns all resolved tickets when status is closed' do
        @agent.make_current
        @account.tickets.destroy_all
        sr_ticket = create_ticket(ticket_type: 'Service Request', requester_id: User.current.id, status: 4)
        incident = create_ticket(requester_id: User.current.id, status: 4)
        requested_items = ServiceBot::Msteams::MyTickets.new(params: payload(status: 'resolved'), status: :resolved, scope: :resolved_and_closed_tickets)
        expect(requested_items.send(:payload)).to eq(expected_payload(params: { response_type: :resolved_tickets_response, ticket1: incident, ticket2: sr_ticket }))
      end

      it 'when resolved tickets size is greater than 3' do
        @agent.make_current
        @account.tickets.destroy_all
        create_ticket(ticket_type: 'Service Request', requester_id: User.current.id)
        create_ticket(ticket_type: 'Service Request', requester_id: User.current.id)
        requested_items = ServiceBot::Msteams::MyTickets.new(params: payload(status: 'open'), status: :open, scope: :unresolved )
        expect(requested_items.send(:template_params).dig(:meta, :tickets_count)).to be 2
        requested_items.call
      end
    end
  end

  describe '#payload' do
    let(:params) { { channel_context: { fs_request_id: 'abc-123', user_email: 'abc@example.com' } }.with_indifferent_access }
    subject(:handler) { described_class.new(params: params, scope: :unresolved, status: :open) }

    before do
      allow(handler).to receive(:template_params).and_return({ some_key: 'some_value' })
    end

    context 'when mee_msteams_streaming? is true' do
      before do
        allow(Account.current).to receive(:mee_msteams_streaming?).and_return(true)
        allow(handler).to receive(:dm_or_streaming_payload).and_return(:streaming_payload_result)
      end

      it 'calls dm_or_streaming_payload and returns its result' do
        expect(handler.send(:payload)).to eq(:streaming_payload_result)
      end
    end

    context 'when mee_msteams_streaming? is false' do
      before do
        allow(Account.current).to receive(:mee_msteams_streaming?).and_return(false)
        allow_any_instance_of(ServiceBot::Actions::MessagePayloadFactory).to receive(:teams_dm_payload).and_return(:dm_payload_result)
      end

      it 'builds and returns teams_dm_payload from MessagePayloadFactory' do
        expect(handler.send(:payload)).to eq(:dm_payload_result)
      end
    end
  end
end
