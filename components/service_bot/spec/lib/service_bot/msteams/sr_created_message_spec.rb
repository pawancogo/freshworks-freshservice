# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ServiceBot::Msteams::SrCreatedMessage do
  include TicketHelper

  describe '#call' do
    context 'when scope is DM' do
      it 'shows sr succesfully created message to user' do
        @agent.make_current
        ticket = create_ticket({ status: 2, requester_id: User.current.id })
        allow(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).and_return(double('PostMessage', call: 'success'))
        subject = ServiceBot::Msteams::SrCreatedMessage.new(params: { ticket: ticket, user_email: 'me@suryadavinci.onmicrosoft.com', item_name: 'Office Desktop' })
        expect(subject.call).to eq('success')
      end
    end

    context 'when scope is GROUP' do
      it 'post context switch message and ticket card' do
        @agent.make_current
        ticket = create_ticket({ status: 2, requester_id: User.current.id })
        allow(ServiceBot::Actions::PostMessage).to receive(:new).twice.with(payload: anything).and_return(double('PostMessage', call: 'success'))
        subject = ServiceBot::Msteams::SrCreatedMessage.new(params: { context_switch_message: 'context switched', ticket: ticket, user_email: 'me@suryadavinci.onmicrosoft.com', item_name: 'Office Desktop', channel_context: { scope: 'GROUP', group_id: '1234', channel_thread_id: '1234455' } })
        expect(subject.call).to eq('success')
      end
    end
  end

  describe '#payload' do
    let(:params) { { channel_context: { fs_request_id: 'abc-123' } }.with_indifferent_access }
    let(:ticket) { Helpdesk::Ticket.new(subject: Faker::Lorem.characters(number: 20), email: Faker::Internet.email, priority: 1, status: 2, group_id: 5, due_by: '01-01-2025') }
    let(:ticket_details) { { status: { id: 2, name: 'Draft' }, subject: 'Subject', ticket_link: 'Ticket Link', human_display_id: 2 } }
    subject(:handler) { described_class.new(params: params) }

    before do
      allow(handler).to receive(:ticket).and_return(ticket)
      allow(handler).to receive(:ticket_details).and_return(ticket_details)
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
