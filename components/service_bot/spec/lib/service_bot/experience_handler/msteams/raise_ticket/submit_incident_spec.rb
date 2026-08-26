# frozen_string_literal: true
require 'spec_helper'
require_relative './raise_ticket_payload_helper.rb'
RSpec.describe ServiceBot::ExperienceHandler::Msteams::RaiseTicket::SubmitIncident do
  include RaiseTicketPayloadHelper
  include TicketHelper

  def redis_messages
    {
      'subject' => 'FW-WIFI network is not listed under wifi',
      'conversation_summary' => 'I have issues with my wifi. The FW-WIFI network is not listed under wifi.',
      'conversation_history' => [{ 'message' => 'These steps did not help. An agent would do I guess.', 'user_type' => 'user', 'timestamp' => '2025-02-13T15:34:34Z' }]
    }
  end

  before(:each) do
    @account.make_current
    @agent.make_current
  end

  context 'when form is invalid' do
    it 'calls incident form calls' do
      allow_any_instance_of(ServiceBot::ExperienceHandler::Msteams::RaiseTicket::RaiseTicketInTeams).to receive(:call).and_return('incident_form')
      submit_ticket = ServiceBot::ExperienceHandler::Msteams::RaiseTicket::SubmitIncident.new(params: payload).call
      expect(submit_ticket).to eq('incident_form')
    end
  end

  context 'when form is valid' do
    it 'enqueue a sidekiq' do
      allow(BaseRedis).to receive(:key_exists?).with('PREFILLED_INCIDENT_SUMMARY:1:1:b075179c-c9cb-4e24-9c9a-3ef432279aa9').and_return(redis_messages.to_json)
      allow(BaseRedis).to receive(:get_key).with('PREFILLED_INCIDENT_SUMMARY:1:1:b075179c-c9cb-4e24-9c9a-3ef432279aa9').and_return(redis_messages.to_json)
      allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:valid?).and_return(true)
      allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:execute).and_return(true)
      allow_any_instance_of(ItilWebhook::WebhookCentralConcern).to receive(:eligible_for_webhook?).and_return(true)
      ticket = Helpdesk::Ticket.new(id: 101, requester_id: @agent.id, subject: Faker::Lorem.characters(number: 20))
      allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:incident_ticket).and_return(ticket)
      erb_double = instance_double(ERB)
      allow(erb_double).to receive(:result).and_return("mocked output")
      allow(ERB).to receive(:new).and_return(erb_double)
      params = payload({ scope: 'personal' }).merge({ message: I18n.t("answer_bot.ticket_created"), ticket_id: ticket.id, user_id: @agent.id })
      expect(SidekiqWorker).to receive(:enqueue).with(ServiceBot::ExperienceHandler::Msteams::TicketConfirmationMessageWorker, params).once
      ServiceBot::ExperienceHandler::Msteams::RaiseTicket::SubmitIncident.new(params: params).call
      job = Sidekiq::Queues.jobs_by_queue["freshchannel_config"]
      expect(job.size == 1)
    end
  end

  context 'ticket creation failed' do
    it "shows error message" do
      allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:valid?).and_return(true)
      allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:execute).and_return(false)
      ticket = create_ticket
      allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:incident_ticket).and_return(ticket)
      params = payload({ scope: 'personal' }).merge({ message: I18n.t("answer_bot.ticket_created"), ticket_id: ticket.id, user_id: @agent.id })
      value = ServiceBot::ExperienceHandler::Msteams::RaiseTicket::SubmitIncident.new(params: params).call
      expect(value).to eq(ticket_creation_failed)
    end
  end

  context 'when multi modal support is enabled' do
    it 'includes attachments in the payload' do
      allow_any_instance_of(Account).to receive(:mee_multi_modal_support?).and_return(true)
      allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:valid?).and_return(true)
      allow_any_instance_of(ServiceBot::Services::RaiseIncident).to receive(:execute).and_return(true)
      allow_any_instance_of(ServiceBot::ExperienceHandler::Msteams::RaiseTicket::SubmitIncident).to receive(:send_ticket_created_confirmation_message).and_return('incident_form')
      raised_incident_instance = instance_double(ServiceBot::Services::RaiseIncident, valid?: true, execute: true)
      expect(ServiceBot::Services::RaiseIncident).to receive(:new) do |args|
        expect(args[:payload]).to have_key(:attachments)
        raised_incident_instance
      end
      submit_ticket = ServiceBot::ExperienceHandler::Msteams::RaiseTicket::SubmitIncident.new(params: payload).call
      expect(submit_ticket).to eq('incident_form')
    end
  end

  describe '#messages' do
    let(:instance) { described_class.new(params: {}) }
    before do
      instance.instance_variable_set(:@account, nil)
    end

    it 'returns nil if draft key does not exists in redis' do
      allow(instance).to receive(:draft_key).and_return('some_key')
      allow(BaseRedis).to receive(:get_key).with('some_key').and_return(nil)
      expect(instance.send(:messages)).to eq({ 'conversation_history' => [], 'conversation_summary' => '', 'subject' => '' })
    end
  end

  describe '#conversation_history' do
    let(:user) { instance_double(User, name: 'Test User') }
    let(:account) { instance_double(Account, mee_multi_modal_support?: multi_modal_enabled) }
    let(:multi_modal_enabled) { true }
    let(:fs_attachments) { { 123 => instance_double(Helpdesk::Attachment, canonical_url: 'https://cdn.example.com/file1.png') } }

    let(:conversation_history_data) do
      {
        'conversation_history' => [
          { 'timestamp' => '2025-02-20T05:46:04Z', 'message' => 'Sample message', 'user_type' => 'bot', 'attachments' => [{ 'id' => 123, 'file_name' => 'file1.png', 'url' => 'https://www.example.com/file1.png?X-Amz-Date=20250613T120000Z&X-Amz-Expires=3600&X-Amz-Signature=abc123', 'file_size' => 0 }] },
          { 'timestamp' => '2025-02-20T05:46:04Z', 'message' => 'Sample message', 'user_type' => 'admin', 'attachments' => [] }
        ]
      }
    end

    let(:instance) { described_class.new(params: {}) }

    before do
      allow(instance).to receive(:messages).and_return(conversation_history_data)
      allow(Account).to receive(:current).and_return(account)
      allow(User).to receive(:current).and_return(user)
      allow(ServiceBot::Utils::AttachmentRepository).to receive_message_chain(:new, :saved_attachments).and_return(fs_attachments)
    end

    it 'modifies the user_type to Servicebot when it is not user' do
      result = instance.conversation_history
      expect(result[0]['name']).to eq('Servicebot')
      expect(result[1]['name']).to eq('Servicebot')
    end

    it 'returns empty array if conversation history is blank' do
      allow(instance).to receive(:messages).and_return({ 'conversation_history' => [] })
      expect(instance.conversation_history).to eq([])
    end

    it 'includes attachments with fresh URLs when multi modal is enabled' do
      result = instance.conversation_history
      expect(result[0]['attachments']).to eq([
        {
          'id' => 123,
          'file_name' => 'file1.png',
          'url' => 'https://cdn.example.com/file1.png',
          'file_size' => 0
        }
      ])
      expect(result[1]['attachments']).to eq([])
    end

    it 'does not include attachments when multi modal support is disabled' do
      allow(account).to receive(:mee_multi_modal_support?).and_return(false)
      result = instance.conversation_history
      expect(result[0]['attachments']).to eq([])
      expect(result[1]['attachments']).to eq([])
    end

    it 'falls back to original URL when fs attachment is missing' do
      allow(ServiceBot::Utils::AttachmentRepository).to receive_message_chain(:new, :saved_attachments).and_return({})
      result = instance.conversation_history
      expect(result[0]['attachments']).to eq([
        {
          'id' => 123,
          'file_name' => 'file1.png',
          'url' => 'https://www.example.com/file1.png?X-Amz-Date=20250613T120000Z&X-Amz-Expires=3600&X-Amz-Signature=abc123',
          'file_size' => 0
        }
      ])
    end
  end

  describe '#rendered_conversation_history' do
    let(:instance) { described_class.new(params: {}) }
    before do
      allow(instance).to receive(:conversation_history).and_return([])
    end
    it 'returns an empty string when conversation_history is empty' do
      expect(instance.rendered_conversation_history).to eq('')
    end
  end
end
