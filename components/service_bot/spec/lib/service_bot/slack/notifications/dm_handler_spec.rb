# frozen_string_literal: false
require 'spec_helper'

RSpec.describe ServiceBot::Slack::Notifications::DmHandler do
  include TicketHelper
  include NoteHelper
  include Itil::ApprovalHelper

  let(:obj) { described_class }

  before_all do
    @requester = add_new_user(@account, { active: true })
    Account.current.main_portal_from_cache.make_current
  end

  context 'sends notification for valid notifier' do
    context 'when ticket reply action is performed' do
      it 'calls ticket_reply handler' do
        allow_any_instance_of(ServiceBot::Slack::Notifications::Dm::TicketReply).to receive(:call).and_return('ticket_reply')
        expect(obj.new(config_name: :ticket_reply, object_id: note.id, options: {}).call).to eq('ticket_reply')
      end
    end

    context 'when ticket note action is performed' do
      it 'calls ticket_reply handler' do
        allow_any_instance_of(ServiceBot::Slack::Notifications::Dm::TicketReply).to receive(:call).and_return('ticket_note')
        expect(obj.new(config_name: :ticket_note, object_id: note.id, options: {}).call).to eq('ticket_note')
      end
    end

    context 'when welcome_message action is performed' do
      it 'calls welcome_message handler' do
        allow_any_instance_of(ServiceBot::Slack::Notifications::Dm::WelcomeMessage).to receive(:call).and_return('welcome_message')
        expect(obj.new(config_name: :welcome_message, object_id: note.id, options: { notifier_id: @requester.id}).call).to eq('welcome_message')
      end
    end

    context 'when ticket confirmation action is performed' do
      it 'calls ticket_confirmation handler' do
        allow_any_instance_of(ServiceBot::Slack::Notifications::Dm::TicketConfirmation).to receive(:call).and_return('ticket_confirmation')
        expect(obj.new(config_name: :ticket_confirmation, object_id: note.id, options: { doer_id: @requester.id}).call).to eq('ticket_confirmation')
      end
    end
  end

  context 'does not send notification for invalid notifier' do
    it 'returns for invalid notifier' do
      allow_any_instance_of(User).to receive(:deactivated_user?).and_return(true)
      allow_any_instance_of(ServiceBot::Slack::Notifications::Dm::TicketReply).to receive(:call).and_return('ticket_note')
      expect(obj.new(config_name: :ticket_reply, object_id: note.id, options: {}).call).to be nil
    end
  end

  context 'when sr_approval action is performed' do
    it 'calls approval_notification handler' do
      allow_any_instance_of(ServiceBot::Slack::Notifications::Dm::ApprovalNotification).to receive(:call).and_return('sr_approval')
      expect(obj.new(config_name: :sr_approval, object_id: approval.id, options: { approver_id: approval.member_id }).call).to eq('sr_approval')
    end
  end

  context 'when change_approval action is performed' do
    it 'calls approval_notification handler' do
      allow_any_instance_of(ServiceBot::Slack::Notifications::Dm::ApprovalNotification).to receive(:call).and_return('change_approval')
      expect(obj.new(config_name: :sr_approval, object_id: approval.id, options: { approver_id: approval.member_id }).call).to eq('change_approval')
    end
  end

  context 'when ticket_status_change action is performed' do
    it 'calls ticket_status_change handler' do
      allow_any_instance_of(ServiceBot::Slack::Notifications::Dm::TicketStatusChange).to receive(:call).and_return('ticket_status_change')
      expect(obj.new(config_name: :ticket_status_change, object_id: ticket.id, options: { doer_id: @requester.id }).call).to eq('ticket_status_change')
    end
  end

  context 'when config is not valid' do
    it 'does not perform anything' do
      obj.new(config_name: "", object_id: ticket.id, options: { doer_id: @requester.id }).call.should be_nil
    end
  end

  describe '#call' do
    let(:slack) { described_class.new(config_name: 'ticket_status_change') }

    before do
      @account.make_current
      allow(slack).to receive(:valid_notifier).and_return(true)
      allow(slack).to receive(:notify_to).and_return(User.first)
      allow(slack).to receive(:set_locale)
    end

    it 'calls set_locale when notify_to is valid' do
      expect(slack).to receive(:set_locale)
      slack.call
    end

    context 'when valid_notifier is false' do
      it 'does not call set_locale' do
        allow(slack).to receive(:valid_notifier).and_return(false)
        expect(slack).not_to receive(:set_locale)
        slack.call
      end
    end
  end

  describe "#set_locale" do
    let(:account) { double("Account") }
    let(:locale_methods) { double("Helpdesk::Utils::LocaleMethods") }
    let(:config_name) { :welcome_message }

    subject { described_class.new(config_name: config_name) }

    before do
      allow(Helpdesk::Utils::LocaleMethods).to receive(:set_locale)
      allow(Account).to receive(:current).and_return(account)
    end

    it "calls set_locale" do
      expect(Helpdesk::Utils::LocaleMethods).to receive(:set_locale)
      subject.send(:set_locale)
    end
  end

  def note
    create_note({ source: 0, ticket_id: ticket.id, user_id: @requester.id, body: 'test' })
  end

  def ticket
    create_ticket({ requester_id: @requester.id, responder_id: @agent.id })
  end

  def approval
    create_service_request_approval(approvable: ticket, member_id: @requester.id, status: 0)
  end
end
