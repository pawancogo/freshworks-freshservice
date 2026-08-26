# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Notifications::Approval, type: :model do
  include Itil::ApprovalsHelper
  include TicketHelper

  let(:ticket) { create_ticket }
  let(:approval) do
    Itil::Approval.new(
      id: 123,
      member: @agent,
      approvable: ticket,
      approvable_type: 'Helpdesk::Ticket',
      user: @agent,
      approval_status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested]
    )
  end

  let(:test_instance) do
    approval.tap do |a|
      a.extend(ServiceBot::Notifications::Approval)
      a.instance_variable_set(:@model_changes, { user_id: [nil, @agent.id] })
      allow(a).to receive(:run_through_channels)
      allow(a).to receive(:valid_approver?).and_return(true)
      allow(a).to receive(:config_name).and_return(:sr_approval)
    end
  end

  describe 'rescue handling' do
    before do
      allow(Rails.logger).to receive(:error)
      allow(ServiceBot::VaNotification).to receive(:enabled?).and_return(true)
    end

    context 'when notify_channels raises an error' do
      before do
        allow(test_instance).to receive(:run_through_channels).and_raise(StandardError, 'Approval notification failed')
      end

      it 'logs the error and continues execution' do
        expect(Rails.logger).to receive(:error).with('Approval Notify Channel Error: Approval notification failed')
        expect { test_instance.safe_send(:notify_channels) }.not_to raise_error
      end
    end

    context 'when run_through_channels raises different types of errors' do
      it 'handles StandardError' do
        allow(test_instance).to receive(:run_through_channels).and_raise(StandardError, 'Standard error occurred')
        expect(Rails.logger).to receive(:error).with('Approval Notify Channel Error: Standard error occurred')
        expect { test_instance.safe_send(:notify_channels) }.not_to raise_error
      end

      it 'handles RuntimeError' do
        allow(test_instance).to receive(:run_through_channels).and_raise(RuntimeError, 'Runtime error occurred')
        expect(Rails.logger).to receive(:error).with('Approval Notify Channel Error: Runtime error occurred')
        expect { test_instance.safe_send(:notify_channels) }.not_to raise_error
      end
    end

    context 'when notify_channels is true' do
      before do
        allow(test_instance).to receive(:notify_channels?).and_return(true)
        allow(test_instance).to receive(:model_changes).and_return({ user_id: [nil, @agent.id] })
        allow(test_instance).to receive(:model_changed?).with(:user_id).and_return(true)
        allow(test_instance).to receive(:rerequested?).and_return(false)
      end

      it 'executes the notification logic' do
        expect(test_instance).to receive(:run_through_channels).with(hash_including(:config_name))
        test_instance.safe_send(:notify_channels)
      end

      it 'calls run_through_channels for member notification when conditions are met' do
        allow(test_instance).to receive(:valid_approver?).with(test_instance.member).and_return(true)
        expect(test_instance).to receive(:run_through_channels).with(hash_including(:config_name))
        test_instance.safe_send(:notify_channels)
      end

      it 'calls run_through_channels for delegatee notification when conditions are met' do
        test_instance.delegatee = @agent
        allow(test_instance).to receive(:valid_approver?).with(test_instance.delegatee).and_return(true)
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
