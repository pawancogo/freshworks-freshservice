# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../static_actions_intent_payload_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::V2::StaticActions::ShowSpecificTicket::Dm do
  include StaticActionsIntentPayloadHelper
  include TicketHelper
  include Itil::ChangeHelper

  let(:obj) { described_class }
  before_all do
    Account.current.main_portal_from_cache.make_current
  end

  context 'when ticket type is service request' do
    it 'calls Ticket update notification handler' do
      @agent.make_current
      ticket = create_ticket(ticket_type: 'Service Request')
      expect_any_instance_of(ServiceBot::Msteams::Notifications::TicketUpdateNotification).to receive(:call).once
      obj.new(params: payload(query: ticket.human_display_id, action: 'show_specific_ticket')).call
    end
  end

  context 'when ticket type is incident' do
    it 'calls Ticket update notification handler' do
      @agent.make_current
      ticket = create_ticket
      expect_any_instance_of(ServiceBot::Msteams::Notifications::TicketUpdateNotification).to receive(:call).once
      obj.new(params: payload(query: ticket.human_display_id, action: 'show_specific_ticket')).call
    end
  end

  context 'when ticket type is change' do
    it 'skips Ticket update notification handler call' do
      requester = add_new_user(@account)
      requester.make_current
      change = create_change({ requester_id: requester.id, planned_start_date: nil, planned_end_date: nil })
      expect_any_instance_of(ServiceBot::Msteams::Notifications::TicketUpdateNotification).to receive(:call).never
      obj.new(params: payload(query: change.human_display_id, action: 'show_specific_ticket')).call
    end
  end

  context 'when user is a requester' do
    it 'calls Ticket update notification handler' do
      requester = add_new_user(@account)
      @agent.make_current
      ticket = create_ticket(requester_id: requester.id)
      expect_any_instance_of(ServiceBot::Msteams::Notifications::TicketUpdateNotification).to receive(:call).once
      obj.new(params: payload(query: ticket.human_display_id, action: 'show_specific_ticket')).call
    end
  end

  context 'When ticket is not valid' do
    it 'Post ticket not found message' do
      requester = add_new_user(@account)
      requester.make_current
      ticket = create_ticket(requester_id: requester.id)
      show_specific_ticket = obj.new(params: payload(query: "REQ-#{ticket.display_id}", action: 'show_specific_ticket'))
      expect(show_specific_ticket.send(:ticket_not_found_payload).teams_dm_payload).to eq(ticket_not_found(requester))
    end
  end

  describe '#payload' do
    let(:params) { { channel_context: { fs_request_id: 'abc-123' } }.with_indifferent_access }
    subject(:handler) { described_class.new(params: params) }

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
