# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::Message::Slack::AutoTicketCreationMethods, type: :unit do
  include TicketHelper

  let(:test_class) do
    Class.new do
      include ServiceBot::Message::Slack::AutoTicketCreationMethods

      def initialize(params)
        @params = params
      end
    end
  end

  let(:workspace_id) { 'WORKSPACE123' }
  let(:thread_id) { '1234567.000100' }

  let(:params) do
    {
      channel_context: {
        channel_thread_id: thread_id,
        channel_unique_id: workspace_id,
        group_whitelist_state: 1,
        channel_type: 'SLACK'
      }
    }.with_indifferent_access
  end

  let(:instance) { test_class.new(params) }
  let(:workspace_double) { double('CurrentWorkspace', configs: { 'auto_incident_creation' => true }.with_indifferent_access) }
  let(:ticket) { create_ticket(status: Ticket::TicketField::TicketStatus::OPEN, requester_id: @agent.id) }

  before do
    @agent.make_current
  end

  describe '#va_auto_incident_creation_enabled?' do
    before do
      allow(ServiceBot::Slack::CurrentWorkspace).to receive(:new).with(workspace_id: workspace_id).and_return(workspace_double)
    end

    context 'when all conditions are met' do
      before do
        allow_any_instance_of(Account).to receive(:mee_slack_auto_ticket_creation?).and_return(true)
        allow_any_instance_of(Account).to receive(:va_auto_incident_creation?).and_return(true)
        allow_any_instance_of(Account).to receive(:mee_agent_live_handover?).and_return(true)
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:mee_channel_form_filling_disabled?).and_return(true)
      end

      it 'returns true' do
        expect(instance.va_auto_incident_creation_enabled?).to be true
      end

      it 'memoizes the result' do
        instance.va_auto_incident_creation_enabled?
        allow_any_instance_of(Account).to receive(:mee_slack_auto_ticket_creation?).and_return(false)
        expect(instance.va_auto_incident_creation_enabled?).to be true
      end
    end

    context 'when group_whitelist_state is not 1' do
      let(:params) { super().deep_merge(channel_context: { group_whitelist_state: 0 }) }

      before do
        allow_any_instance_of(Account).to receive(:mee_slack_auto_ticket_creation?).and_return(true)
      end

      it 'returns false' do
        expect(instance.va_auto_incident_creation_enabled?).to be false
      end
    end

    context 'when mee_slack_auto_ticket_creation is false' do
      before do
        allow_any_instance_of(Account).to receive(:mee_slack_auto_ticket_creation?).and_return(false)
      end

      it 'returns false' do
        expect(instance.va_auto_incident_creation_enabled?).to be false
      end
    end
  end

  describe '#sync_response_to_ticket' do
    let(:note_double) { instance_double(Helpdesk::Note, save_note: true) }

    before do
      allow(instance).to receive(:va_auto_incident_creation_enabled?).and_return(true)
      allow(instance).to receive(:auto_ticket).and_return(ticket)
    end

    context 'when conditions are met' do
      it 'creates note with user attributes when bot is false' do
        allow(ticket.notes).to receive(:build).and_return(note_double)
        instance.sync_response_to_ticket(bot: false, reply: 'User message')
        expect(ticket.notes).to have_received(:build).with(hash_including(incoming: true, private: false))
        expect(note_double).to have_received(:save_note)
      end

      it 'creates note with bot attributes when bot is true' do
        allow(ticket.notes).to receive(:build).and_return(note_double)
        instance.sync_response_to_ticket(bot: true, reply: 'Bot response')
        expect(ticket.notes).to have_received(:build).with(hash_including(incoming: false))
      end
    end

    context 'when va_auto_incident_creation_enabled is false' do
      it 'returns early' do
        allow(instance).to receive(:va_auto_incident_creation_enabled?).and_return(false)
        expect(ticket.notes).not_to receive(:build)
        instance.sync_response_to_ticket(bot: false, reply: 'Test')
      end
    end

    context 'when auto_ticket is nil' do
      it 'returns early' do
        allow(instance).to receive(:auto_ticket).and_return(nil)
        expect { instance.sync_response_to_ticket(bot: false, reply: 'Test') }.not_to raise_error
      end
    end

    context 'when exception occurs' do
      it 'logs error and rescues' do
        notes_double = double('notes')
        allow(ticket).to receive(:notes).and_return(notes_double)
        allow(notes_double).to receive(:build).and_raise(StandardError, 'DB error')
        allow(Rails.logger).to receive(:error)
        expect { instance.sync_response_to_ticket(bot: false, reply: 'Test') }.not_to raise_error
        expect(Rails.logger).to have_received(:error).with("Failed to save note to auto ticket #{ticket.display_id}: DB error")
      end
    end
  end

  describe '#auto_ticket' do
    it 'returns threadable from slack_thread' do
      slack_thread = double('SlackThread', threadable: ticket)
      allow(instance).to receive(:slack_thread).and_return(slack_thread)
      expect(instance.auto_ticket).to eq(ticket)
    end

    it 'returns nil when slack_thread is nil' do
      allow(instance).to receive(:slack_thread).and_return(nil)
      expect(instance.auto_ticket).to be_nil
    end
  end

  describe '#slack_thread' do
    it 'finds servicebot thread with auto_ticket scope' do
      thread = ServicebotThread.create!(
        account_id: Account.current.id,
        user_id: @agent.id,
        threadable: ticket,
        thread_id: thread_id,
        channel: :slack,
        scope: :group_scope,
        meta: { auto_ticket: true }
      )
      expect(instance.slack_thread).to eq(thread)
    end

    it 'returns nil when thread does not exist' do
      no_thread_params = params.deep_merge(channel_context: { channel_thread_id: 'non_existent_thread' })
      no_thread_instance = test_class.new(no_thread_params)
      expect(no_thread_instance.slack_thread).to be_nil
    end

    it 'memoizes the result' do
      ServicebotThread.create!(
        account_id: Account.current.id,
        user_id: @agent.id,
        threadable: ticket,
        thread_id: thread_id,
        channel: :slack,
        scope: :group_scope,
        meta: { auto_ticket: true }
      )
      expect(ServicebotThread).to receive(:auto_ticket).once.and_call_original
      instance.slack_thread
      instance.slack_thread
    end
  end

  describe '#get_live_help_url' do
    it 'returns agent_live_link from config' do
      handover_config = { SLACK: { agent_live_link: 'https://example.com/live' } }
      allow(Config).to receive(:agent_handover_links).and_return(double(config: handover_config))
      expect(instance.get_live_help_url).to eq('https://example.com/live')
    end

    it 'returns nil when config is nil' do
      allow(Config).to receive(:agent_handover_links).and_return(nil)
      expect(instance.get_live_help_url).to be_nil
    end

    it 'returns nil when channel_type is nil' do
      nil_channel_params = params.deep_merge(channel_context: { channel_type: nil })
      instance_with_nil = test_class.new(nil_channel_params)
      handover_config = { SLACK: { agent_live_link: 'https://example.com' } }
      allow(Config).to receive(:agent_handover_links).and_return(double(config: handover_config))
      expect(instance_with_nil.get_live_help_url).to be_nil
    end
  end

  describe '#workspace_id' do
    it 'returns channel_unique_id from params' do
      expect(instance.workspace_id).to eq('WORKSPACE123')
    end
  end

  describe '#current_workspace' do
    it 'returns CurrentWorkspace instance' do
      allow(ServiceBot::Slack::CurrentWorkspace).to receive(:new).with(workspace_id: workspace_id).and_return(workspace_double)
      expect(instance.current_workspace).to eq(workspace_double)
    end
  end

  describe '#group_whitelist_state' do
    it 'returns group_whitelist_state from params' do
      expect(instance.group_whitelist_state).to eq(1)
    end
  end

  describe '#auto_ticket_note_attributes' do
    it 'returns correct attributes for user reply' do
      attrs = instance.auto_ticket_note_attributes(bot: false, reply: 'User message')
      expect(attrs[:incoming]).to be true
      expect(attrs[:private]).to be false
      expect(attrs[:source]).to eq(Helpdesk::Note::SOURCE_KEYS_BY_TOKEN['note'])
      expect(attrs[:user_id]).to eq(User.current.id)
      expect(attrs[:note_body_attributes][:body_html]).to eq('User message')
    end

    it 'returns correct attributes for bot reply' do
      attrs = instance.auto_ticket_note_attributes(bot: true, reply: 'Bot response')
      expect(attrs[:incoming]).to be false
      expect(attrs[:user_id]).to eq(Account.current.system_user_from_cache.id)
      expect(attrs[:note_body_attributes][:body_html]).to include('Posted by Slack Servicebot')
    end
  end

  describe '#add_bot_signature' do
    it 'appends bot signature to reply' do
      result = instance.add_bot_signature('Hello')
      expect(result).to eq("Hello<p><br><em><small><u>Posted by Slack Servicebot</u></small></em></p>")
    end
  end
end
