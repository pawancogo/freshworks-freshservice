# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Notifications::Ticket, type: :model do
  include TicketHelper
  let(:ticket) { create_ticket }
  let(:test_instance) do
    ticket.tap do |t|
      t.extend(ServiceBot::Notifications::Ticket)
      t.instance_variable_set(:@model_changes, { status: [1, 2] })
      allow(t).to receive(:run_through_channels)
      allow(t).to receive(:requester_has_email?).and_return(true)
      allow(t).to receive(:different_actor?).and_return(true)
      allow(t).to receive(:send_resolved_notification?).and_return(true)
      allow(t).to receive(:send_responder_notification?).and_return(false)
      allow(t).to receive(:send_update_notification?).and_return(false)
    end
  end

  describe 'rescue handling' do
    before do
      allow(Rails.logger).to receive(:error)
      allow(ServiceBot::VaNotification).to receive(:enabled?).and_return(true)
    end

    context 'when notify_channels raises an error' do
      before do
        allow(test_instance).to receive(:run_through_channels).and_raise(StandardError, 'Channel notification failed')
      end

      it 'logs the error and continues execution' do
        expect(Rails.logger).to receive(:error).with('Ticket Notify Channel Error: Channel notification failed')
        expect { test_instance.safe_send(:notify_channels) }.not_to raise_error
      end
    end

    context 'when run_through_channels raises different types of errors' do
      it 'handles StandardError' do
        allow(test_instance).to receive(:run_through_channels).and_raise(StandardError, 'Standard error occurred')
        expect(Rails.logger).to receive(:error).with('Ticket Notify Channel Error: Standard error occurred')
        expect { test_instance.safe_send(:notify_channels) }.not_to raise_error
      end

      it 'handles RuntimeError' do
        allow(test_instance).to receive(:run_through_channels).and_raise(RuntimeError, 'Runtime error occurred')
        expect(Rails.logger).to receive(:error).with('Ticket Notify Channel Error: Runtime error occurred')
        expect { test_instance.safe_send(:notify_channels) }.not_to raise_error
      end
    end

    context 'when notify_channels is false' do
      before do
        allow(test_instance).to receive(:notify_channels?).and_return(false)
        allow(test_instance).to receive(:interested_properties?).and_return(true)
        allow(ServiceBot::VaNotification).to receive(:enabled?).and_return(true)
      end

      it 'does not execute the notification logic' do
        expect(test_instance).not_to receive(:run_through_channels)
        test_instance.safe_send(:notify_channels)
      end
    end
  end

  describe '#notify_agent_groups' do
    before do
      allow(Rails.logger).to receive(:error)
      allow(ServiceBot::VaNotification).to receive(:enabled?).and_return(true)
      allow(test_instance).to receive(:interested_properties?).and_return(true)
      allow(test_instance).to receive(:ticket_group_updated_config).and_return({ config_name: :group_updated })
      allow(test_instance).to receive(:ticket_status_or_priority_changed_config).with(group_notify: true).and_return({ config_name: :ticket_status_or_priority_changed, group_notify: true })
    end

    context 'when notify_channels? is false' do
      it 'returns early without executing notification logic' do
        allow(test_instance).to receive(:notify_channels?).and_return(false)
        expect(test_instance).not_to receive(:run_through_channels)
        test_instance.safe_send(:notify_agent_groups)
      end
    end

    context 'when notify_channels? is true' do
      context 'when run_through_channels raises different types of errors' do
        before do
          allow(test_instance).to receive(:notify_channels?).and_return(true)
          allow(test_instance).to receive(:send_group_assigned_notification?).and_return(true)
          allow(test_instance).to receive(:send_update_group_notification?).and_return(false)
        end

        it 'logs the error and continues execution when run_through_channels raises StandardError' do
          allow(test_instance).to receive(:run_through_channels).and_raise(StandardError, 'Agent groups notification failed')
          expect(Rails.logger).to receive(:error).with('Ticket Notify Agent Groups Channel Error: Agent groups notification failed')
          expect { test_instance.safe_send(:notify_agent_groups) }.not_to raise_error
        end

        it 'logs the error and continues execution when run_through_channels raises RuntimeError' do
          allow(test_instance).to receive(:run_through_channels).and_raise(RuntimeError, 'Runtime error in agent groups')
          expect(Rails.logger).to receive(:error).with('Ticket Notify Agent Groups Channel Error: Runtime error in agent groups')
          expect { test_instance.safe_send(:notify_agent_groups) }.not_to raise_error
        end

        it 'logs the error and continues execution when run_through_channels raises any other error' do
          allow(test_instance).to receive(:run_through_channels).and_raise(ArgumentError, 'Invalid argument')
          expect(Rails.logger).to receive(:error).with('Ticket Notify Agent Groups Channel Error: Invalid argument')
          expect { test_instance.safe_send(:notify_agent_groups) }.not_to raise_error
        end
      end
    end
  end
end
