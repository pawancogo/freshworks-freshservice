# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Gchat::Notifications::DmHandler, type: :unit do
  include TicketHelper
  include NoteTestHelper

  before do
    @requester = add_new_user(@account, { active: true })
    @account.main_portal_from_cache.make_current
  end

  describe 'NOTIFICATION_HANDLERS' do
    it 'maps config names to handler classes' do
      expect(described_class::NOTIFICATION_HANDLERS[:welcome_message]).to eq(ServiceBot::Gchat::Notifications::Dm::WelcomeMessage)
      expect(described_class::NOTIFICATION_HANDLERS[:ticket_reply]).to eq(ServiceBot::Gchat::Notifications::Dm::TicketReply)
      expect(described_class::NOTIFICATION_HANDLERS[:ticket_note]).to eq(ServiceBot::Gchat::Notifications::Dm::TicketReply)
      expect(described_class::NOTIFICATION_HANDLERS[:ticket_confirmation]).to eq(ServiceBot::Gchat::Notifications::Dm::TicketConfirmation)
      expect(described_class::NOTIFICATION_HANDLERS[:ticket_status_change]).to eq(ServiceBot::Gchat::Notifications::Dm::TicketStatusChange)
      expect(described_class::NOTIFICATION_HANDLERS[:sr_approval]).to eq(ServiceBot::Gchat::Notifications::Dm::ApprovalNotification)
      expect(described_class::NOTIFICATION_HANDLERS[:change_approval]).to eq(ServiceBot::Gchat::Notifications::Dm::ApprovalNotification)
      expect(described_class::NOTIFICATION_HANDLERS[:ticket_survey]).to eq(ServiceBot::Gchat::Notifications::Dm::TicketSurvey)
    end

    it 'supports indifferent access' do
      expect(described_class::NOTIFICATION_HANDLERS['ticket_reply']).to eq(ServiceBot::Gchat::Notifications::Dm::TicketReply)
    end
  end

  describe '#initialize' do
    it 'stores channel, config_name, object_id and options' do
      handler = described_class.new(
        channel: :service_bot_gchat,
        config_name: 'welcome_message',
        object_id: 42,
        options: { 'notifier_id' => @requester.id }
      )
      expect(handler.instance_variable_get(:@channel)).to eq(:service_bot_gchat)
      expect(handler.instance_variable_get(:@config_name)).to eq(:welcome_message)
      expect(handler.instance_variable_get(:@obj_id)).to eq(42)
      expect(handler.instance_variable_get(:@options)).to eq({ notifier_id: @requester.id })
    end

    it 'defaults channel to :service_bot_gchat and options to empty hash' do
      handler = described_class.new(config_name: :ticket_survey)
      expect(handler.instance_variable_get(:@channel)).to eq(:service_bot_gchat)
      expect(handler.instance_variable_get(:@obj_id)).to be_nil
      expect(handler.instance_variable_get(:@options)).to eq({})
    end
  end

  describe '#call' do
    let(:mock_handler) { double('handler', call: true) }

    context 'when notify_to cannot be resolved' do
      it 'does not invoke the handler' do
        expect(ServiceBot::Gchat::Notifications::Dm::TicketSurvey).not_to receive(:new)
        described_class.new(config_name: :ticket_survey, object_id: 99_999_999, options: { user_id: 99_999_999 }).call
      end
    end

    context 'when notifier is deactivated' do
      before { allow_any_instance_of(User).to receive(:deactivated_user?).and_return(true) }

      it 'does not invoke the handler' do
        expect(ServiceBot::Gchat::Notifications::Dm::WelcomeMessage).not_to receive(:new)
        described_class.new(config_name: :welcome_message, options: { notifier_id: @requester.id }).call
      end
    end

    context 'when notifier has no email' do
      before { allow_any_instance_of(User).to receive(:email).and_return(nil) }

      it 'does not invoke the handler' do
        expect(ServiceBot::Gchat::Notifications::Dm::WelcomeMessage).not_to receive(:new)
        described_class.new(config_name: :welcome_message, options: { notifier_id: @requester.id }).call
      end
    end

    context 'when notifier is valid for welcome_message' do
      it 'makes user current, sets locale, and delegates to WelcomeMessage' do
        expect(ServiceBot::Gchat::Notifications::Dm::WelcomeMessage).to receive(:new)
          .with(params: { object_id: nil, options: { notifier_id: @requester.id } })
          .and_return(mock_handler)
        expect(Helpdesk::Utils::LocaleMethods).to receive(:set_locale)

        described_class.new(config_name: :welcome_message, options: { notifier_id: @requester.id }).call
      end
    end

    context 'when config_name is ticket_status_change' do
      let(:ticket) { create_ticket(requester_id: @requester.id) }

      it 'resolves notify_to via ticket.requester and delegates to TicketStatusChange' do
        expect(ServiceBot::Gchat::Notifications::Dm::TicketStatusChange).to receive(:new)
          .with(params: { object_id: ticket.id, options: {} })
          .and_return(mock_handler)

        described_class.new(config_name: :ticket_status_change, object_id: ticket.id).call
      end
    end

    context 'when config_name is ticket_reply' do
      let!(:ticket) { create_ticket(requester_id: @requester.id) }
      let!(:note) { create_note(ticket_id: ticket.id, user_id: @agent.id, source: Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['reply']) }

      it 'resolves notify_to via note.notable.requester and delegates to TicketReply' do
        expect(ServiceBot::Gchat::Notifications::Dm::TicketReply).to receive(:new)
          .with(params: { object_id: note.id, options: {} })
          .and_return(mock_handler)

        described_class.new(config_name: :ticket_reply, object_id: note.id).call
      end
    end

    context 'when config_name is ticket_note' do
      let!(:ticket) { create_ticket(requester_id: @requester.id) }
      let!(:note) { create_note(ticket_id: ticket.id, user_id: @agent.id) }

      it 'resolves notify_to via note.notable.requester and delegates to TicketReply handler' do
        expect(ServiceBot::Gchat::Notifications::Dm::TicketReply).to receive(:new)
          .with(params: { object_id: note.id, options: {} })
          .and_return(mock_handler)

        described_class.new(config_name: :ticket_note, object_id: note.id).call
      end
    end

    context 'when config_name is sr_approval' do
      it 'resolves notify_to via approver_id and delegates to ApprovalNotification' do
        expect(ServiceBot::Gchat::Notifications::Dm::ApprovalNotification).to receive(:new)
          .with(params: { object_id: 1, options: { approver_id: @requester.id } })
          .and_return(mock_handler)

        described_class.new(config_name: :sr_approval, object_id: 1, options: { approver_id: @requester.id }).call
      end
    end

    context 'when config_name is change_approval' do
      it 'resolves notify_to via approver_id and delegates to ApprovalNotification' do
        expect(ServiceBot::Gchat::Notifications::Dm::ApprovalNotification).to receive(:new)
          .with(params: { object_id: 2, options: { approver_id: @requester.id } })
          .and_return(mock_handler)

        described_class.new(config_name: :change_approval, object_id: 2, options: { approver_id: @requester.id }).call
      end
    end

    context 'when config_name is ticket_confirmation' do
      let(:ticket) { create_ticket(requester_id: @requester.id) }

      context 'when doer user exists' do
        it 'resolves notify_to via doer_id and delegates to TicketConfirmation' do
          expect(ServiceBot::Gchat::Notifications::Dm::TicketConfirmation).to receive(:new)
            .with(params: { object_id: ticket.id, options: { doer_id: @requester.id } })
            .and_return(mock_handler)

          described_class.new(config_name: :ticket_confirmation, object_id: ticket.id, options: { doer_id: @requester.id }).call
        end
      end

      context 'when doer user does not exist' do
        it 'falls back to system_user_from_cache' do
          system_user = @account.system_user_from_cache
          allow(system_user).to receive(:deactivated_user?).and_return(false)
          allow(system_user).to receive(:email).and_return('system@freshservice.com')
          allow(system_user).to receive(:make_current)

          expect(ServiceBot::Gchat::Notifications::Dm::TicketConfirmation).to receive(:new)
            .with(params: { object_id: ticket.id, options: { doer_id: 99_999_999 } })
            .and_return(mock_handler)

          described_class.new(config_name: :ticket_confirmation, object_id: ticket.id, options: { doer_id: 99_999_999 }).call
        end
      end
    end

    context 'when config_name is ticket_survey' do
      it 'resolves notify_to via user_id and delegates to TicketSurvey' do
        expect(ServiceBot::Gchat::Notifications::Dm::TicketSurvey).to receive(:new)
          .with(params: { object_id: 1, options: { user_id: @requester.id } })
          .and_return(mock_handler)

        described_class.new(config_name: :ticket_survey, object_id: 1, options: { user_id: @requester.id }).call
      end
    end
  end

  describe '#send(:valid_notifier)' do
    it 'returns truthy when user is active with email' do
      handler = described_class.new(config_name: :welcome_message, options: { notifier_id: @requester.id })
      expect(handler.send(:valid_notifier)).to be_truthy
    end

    it 'returns falsey when user is nil' do
      handler = described_class.new(config_name: :welcome_message, options: { notifier_id: 99_999_999 })
      expect(handler.send(:valid_notifier)).to be_falsey
    end

    it 'returns falsey when user is deactivated' do
      allow_any_instance_of(User).to receive(:deactivated_user?).and_return(true)
      handler = described_class.new(config_name: :welcome_message, options: { notifier_id: @requester.id })
      expect(handler.send(:valid_notifier)).to be_falsey
    end
  end

  describe '#send(:ticket)' do
    it 'finds the ticket by object_id' do
      ticket = create_ticket(requester_id: @requester.id)
      handler = described_class.new(config_name: :ticket_status_change, object_id: ticket.id)
      expect(handler.send(:ticket)).to eq(ticket)
    end

    it 'returns nil when ticket does not exist' do
      handler = described_class.new(config_name: :ticket_status_change, object_id: 99_999_999)
      expect(handler.send(:ticket)).to be_nil
    end
  end

  describe '#send(:note)' do
    it 'finds the visible note by object_id' do
      ticket = create_ticket(requester_id: @requester.id)
      note = create_note(ticket_id: ticket.id, user_id: @agent.id)
      expect(note.id).to be_present
      handler = described_class.new(config_name: :ticket_reply, object_id: note.id)
      expect(handler.send(:note)).to eq(note)
    end

    it 'returns nil when note does not exist' do
      handler = described_class.new(config_name: :ticket_reply, object_id: 99_999_999)
      expect(handler.send(:note)).to be_nil
    end
  end

  describe '#send(:doer)' do
    it 'returns the user when found by doer_id' do
      handler = described_class.new(config_name: :ticket_confirmation, options: { doer_id: @requester.id })
      expect(handler.send(:doer)).to eq(@requester)
    end

    it 'falls back to system_user_from_cache when doer_id user not found' do
      handler = described_class.new(config_name: :ticket_confirmation, options: { doer_id: 99_999_999 })
      expect(handler.send(:doer)).to eq(@account.system_user_from_cache)
    end
  end

  describe 'option key normalization on initialize' do
    it 'deep_symbolizes nested string keys in options' do
      handler = described_class.new(
        config_name: :welcome_message,
        options: { 'outer' => { 'inner' => true } }
      )
      expect(handler.instance_variable_get(:@options)).to eq(outer: { inner: true })
    end
  end

  describe 'channel assignment on initialize' do
    it 'stores the given channel' do
      handler = described_class.new(channel: :custom_bot, config_name: :welcome_message)
      expect(handler.instance_variable_get(:@channel)).to eq(:custom_bot)
    end
  end

  describe '#notify_to with unrecognized config_name' do
    it 'returns nil so valid_notifier short-circuits' do
      handler = described_class.new(config_name: :unknown_event, options: {})
      expect(handler.send(:notify_to)).to be_nil
      expect(handler.send(:valid_notifier)).to be_falsey
    end
  end

  describe 'doer resolution when doer_id is omitted' do
    it 'uses system_user_from_cache for ticket_confirmation' do
      handler = described_class.new(config_name: :ticket_confirmation, options: {})
      expect(handler.send(:doer)).to eq(@account.system_user_from_cache)
    end
  end
end
