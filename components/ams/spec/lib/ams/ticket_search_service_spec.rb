# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Ams::TicketSearchService do
  include Ticket::TicketsTestHelper

  before do
    Account.first.make_current
    User.first.make_current
    allow_any_instance_of(Workspace).to receive(:priority_matrix_values_from_cache).and_return(Account.current.priority_matrix_values_from_cache)
    @workspace = Account.current.workspaces.create(name: Faker::Lorem.characters(number: 5), account_id: Account.current.id, state: Workspace::WORKSPACE_STATE[:active], template_type: Workspace::TEMPLATE_TYPE[:facilities], primary: 1)
  end

  let(:inc_type_id) { TicketConstants::ESM_TICKET_TYPES_BY_NAME[TicketConstants::INCIDENT] }
  let(:major_inc_type_id) { TicketConstants::ESM_TICKET_TYPES_BY_NAME[TicketConstants::MAJOR_INCIDENT] }
  let(:test_inc) { create_ticket(ticket_type: TicketConstants::INCIDENT, workspace_id: Workspace.current.display_id) }
  let(:test_major_inc) do
    Current::MajorIncident.mim_event!
    create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT, workspace_id: Workspace.current.display_id)
  end

  describe '#call' do
    context 'when search string is not present' do
      it 'returns search context as :search_ticket_api' do
        obj = described_class.new(params: { ticket_type: inc_type_id })
        expect(obj.safe_send(:search_context)).to be_eql(:search_ticket_api)
      end
    end

    context 'when search string is present' do
      it 'returns search context as :search_ticket_api' do
        obj = described_class.new(params: { ticket_type: inc_type_id, search_string: test_inc.subject })
        expect(obj.safe_send(:search_context)).to be_eql(:tickets_global_search)
      end
    end

    context 'when ticket_type is not present' do
      it 'returns incidents ticket_type_id by default' do
        obj = described_class.new(params: {})
        expect(obj.safe_send(:ticket_type_id)).to be_eql(inc_type_id)
      end
    end

    context 'when major incident ticket_type is passed' do
      it 'returns major_inc_type_id' do
        obj = described_class.new(params: { ticket_type: major_inc_type_id})
        expect(obj.safe_send(:ticket_type_id)).to be_eql(major_inc_type_id)
      end
    end

    context 'with valid params' do
      it 'returns list of tickets' do
        allow_any_instance_of(Search::V2::QueryHandler).to receive(:query_results).and_return(tickets_filter([test_inc.display_id]))
        obj = described_class.new(params: { ticket_type: inc_type_id })
        results = obj.call
        expect(results.count).to be_eql(1)
        expect(results.first.display_id).to be_eql(test_inc.display_id)
      end
    end

    def tickets_filter(ids)
      Account.current.tickets.where(display_id: ids)
    end
  end
end
