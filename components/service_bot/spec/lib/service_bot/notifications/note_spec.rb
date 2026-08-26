# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Notifications::Note, type: :model do
  include NoteTestHelper
  include TicketHelper

  let(:ticket) { create_ticket }
  let(:note) { create_note(ticket_id: ticket.id) }

  let(:test_instance) do
    note.tap do |n|
      n.extend(ServiceBot::Notifications::Note)
      n.notable = ticket
      n.notable_type = 'Helpdesk::Ticket'
      n.user = @agent
      n.user_id = @agent.id
      n.translated_body = 'Test note body'
      n.translation_in_progress = false
      allow(n).to receive(:run_through_channels)
      allow(n).to receive(:note?).and_return(true)
      allow(n).to receive(:email?).and_return(false)
      allow(n).to receive(:document?).and_return(false)
      allow(n).to receive(:private_note?).and_return(false)
      allow(n).to receive(:contextual_collab_note?).and_return(false)
      allow(n).to receive(:notify_requesters?).and_return(true)
      allow(n).to receive(:send_agent_notification?).and_return(true)
      allow(n).to receive(:send_agent_group_notification?).and_return(false)
    end
  end

  describe 'rescue handling' do
    before do
      allow(Rails.logger).to receive(:error)
      allow(ServiceBot::VaNotification).to receive(:enabled?).and_return(true)
    end

    context 'when notify_channels raises an error' do
      before do
        allow(test_instance).to receive(:run_through_channels).and_raise(StandardError, 'Note notification failed')
      end

      it 'logs the error and continues execution' do
        expect(Rails.logger).to receive(:error).with('Note Notify Channel Error: Note notification failed')
        expect { test_instance.safe_send(:notify_channels) }.not_to raise_error
      end
    end

    context 'when run_through_channels raises different types of errors' do
      it 'handles StandardError' do
        allow(test_instance).to receive(:run_through_channels).and_raise(StandardError, 'Standard error occurred')
        expect(Rails.logger).to receive(:error).with('Note Notify Channel Error: Standard error occurred')
        expect { test_instance.safe_send(:notify_channels) }.not_to raise_error
      end

      it 'handles RuntimeError' do
        allow(test_instance).to receive(:run_through_channels).and_raise(RuntimeError, 'Runtime error occurred')
        expect(Rails.logger).to receive(:error).with('Note Notify Channel Error: Runtime error occurred')

        expect { test_instance.safe_send(:notify_channels) }.not_to raise_error
      end
    end

    context 'when notify_channels is true' do
      before do
        allow(test_instance).to receive(:interested_properties?).and_return(true)
        allow(ServiceBot::VaNotification).to receive(:enabled?).and_return(true)
        allow(test_instance).to receive(:contextual_collab_note?).and_return(false)
      end

      it 'executes the notification logic' do
        expect(test_instance).to receive(:run_through_channels).with(hash_including(:config_name))
        test_instance.safe_send(:notify_channels)
      end

      it 'calls run_through_channels for requester notification when conditions are met' do
        allow(test_instance).to receive(:notify_requesters?).and_return(true)
        expect(test_instance).to receive(:run_through_channels).with(hash_including(:config_name))
        test_instance.safe_send(:notify_channels)
      end

      it 'calls run_through_channels for agent notification when conditions are met' do
        allow(test_instance).to receive(:send_agent_notification?).and_return(true)
        expect(test_instance).to receive(:run_through_channels).with(hash_including(:config_name))
        test_instance.safe_send(:notify_channels)
      end
    end

    context 'when notify_channels is false' do
      before do
        allow(test_instance).to receive(:notify_channels?).and_return(false)
        allow(ServiceBot::VaNotification).to receive(:enabled?).and_return(true)
      end

      it 'does not execute the notification logic' do
        expect(test_instance).not_to receive(:run_through_channels)
        test_instance.safe_send(:notify_channels)
      end
    end
  end
end
