# frozen_string_literal: true
require 'spec_helper'
RSpec.describe ServiceBot::Notifications::Note do
  include TicketHelper
  include NoteHelper

  setup :activate_authlogic
  before(:each) { log_in(@agent) }
  let(:dummy_ticket) { create_ticket }

  describe('#notify_channels') do
    context 'when note source is contextual collab note' do
      it 'should not send the notifications' do
        dummy_note = create_note({ ticket_id: dummy_ticket.id, source: 8 })
        expect(dummy_note).not_to receive(:send_requester_notification?)
        dummy_note.send(:notify_channels)
      end
    end

    context 'when note source is not contextual collab note' do
      it 'should send the notifications' do
        dummy_note = create_note({ ticket_id: dummy_ticket.id, source: 2 })
        allow(dummy_note).to receive(:interested_properties?).and_return(true)
        allow(ServiceBot::VaNotification).to receive(:enabled?).and_return(true)
        allow(dummy_note).to receive(:contextual_collab_note?).and_return(false)
        allow(dummy_note).to receive(:send_requester_notification?).and_return(true)
        allow(dummy_note).to receive(:send_agent_notification?).and_return(false)
        allow(dummy_note).to receive(:send_agent_group_notification?).and_return(false)
        allow(dummy_note).to receive(:notify_requesters?).and_return(true)
        allow(dummy_note).to receive(:requester_notification_config).and_return({ config_name: :ticket_note })
        expect(dummy_note).to receive(:run_through_channels).once
        dummy_note.send(:notify_channels)
      end
    end

    context 'when reply content is translated' do
      it 'should send the notifications to requesters' do
        dummy_note = create_note({ ticket_id: dummy_ticket.id, source: 0 })
        allow(dummy_note).to receive(:interested_properties?).and_return(true)
        allow(ServiceBot::VaNotification).to receive(:enabled?).and_return(true)
        allow(dummy_note).to receive(:send_requester_notification?).and_return(true)
        allow(dummy_note).to receive(:requester_notification_config).and_return({ config_name: :ticket_note })
        expect(dummy_note).to receive(:run_through_channels).once
        dummy_note.send(:notify_requesters_in_channels)
      end
    end
  end
end
