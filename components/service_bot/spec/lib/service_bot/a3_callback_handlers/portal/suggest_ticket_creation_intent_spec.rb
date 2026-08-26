# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ServiceBot::A3CallbackHandlers::Portal::SuggestTicketCreationIntent, type: :unit do
  let(:account) { instance_double(Account, id: 1) }
  let(:user) { instance_double(User, id: 2) }
  let(:conversation_id) { '42' }
  let(:ticket_summary) { { subject: 'Printer not working', description: 'User reported printer issue on 2nd floor' } }
  let(:params) do
    {
      product_ticket_id: conversation_id,
      product_user_id: 1,
      intent_params: {
        messages: [{ type: 'text', message_content: { content: 'Try raising a ticket' } }],
        ticket_summary: ticket_summary
      },
      metadata: {
        channel_context: {
          channel_type: 'support_portal',
          event_type: 'message_received',
          rts_channel: 'rts-1',
          request_id: 'req-1'
        }
      }
    }.with_indifferent_access
  end

  def stub_agent_deployed_on_portal(deployed:)
    allow(account).to receive(:chat_ai_agent_studio_enabled?).and_return(deployed)
    allow(AiAgentChannelMapping).to receive(:active_mapping_exists_for_account_channel?)
      .with(account.id, 'support_portal')
      .and_return(deployed)
  end

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(User).to receive(:current).and_return(user)
    allow(account).to receive(:features_included?).with(:custom_translations).and_return(false)
    stub_agent_deployed_on_portal(deployed: true)
    allow(ServiceBot::Rts::PushToRts).to receive_message_chain(:new, :call)
  end

  subject { described_class.new(params: params) }

  describe '#template_name' do
    it 'returns :simple_message' do
      expect(subject.send(:template_name)).to eq(:simple_message)
    end
  end

  describe '#template_params' do
    it 'includes message and raise_a_ticket flag' do
      expect(subject.send(:template_params)).to eq(
        message: 'Try raising a ticket',
        raise_a_ticket: true
      )
    end

    context 'when message_text is blank' do
      let(:params) do
        {
          product_ticket_id: conversation_id,
          intent_params: {
            messages: [{ type: 'text', message_content: { content: '' } }],
            ticket_summary: ticket_summary
          },
          metadata: { channel_context: { rts_channel: 'rts-1', request_id: 'req-1' } }
        }.with_indifferent_access
      end

      it 'falls back to i18n raise_a_ticket_message' do
        result = subject.send(:template_params)
        expect(result[:message]).to eq(I18n.t('answer_bot.templates.raise_a_ticket_message'))
        expect(result[:raise_a_ticket]).to be true
      end
    end
  end

  describe '#call' do
    let(:summary_handler) { instance_double(Freddy::GenerativeAi::PrefilledIncidentSummaryHandler, call: true) }

    it 'stores ticket summary in redis before pushing to RTS' do
      expect(Freddy::GenerativeAi::PrefilledIncidentSummaryHandler).to receive(:new).with(
        params: {
          context: { conversation_id: conversation_id },
          messages: {
            subject: 'Printer not working',
            conversation_summary: 'User reported printer issue on 2nd floor'
          }
        }
      ).and_return(summary_handler)
      expect(summary_handler).to receive(:call)

      subject.call
    end

    context 'when ticket_summary is blank' do
      let(:ticket_summary) { nil }

      it 'skips redis storage and still pushes to RTS' do
        expect(Freddy::GenerativeAi::PrefilledIncidentSummaryHandler).not_to receive(:new)
        expect(ServiceBot::Rts::PushToRts).to receive_message_chain(:new, :call)

        subject.call
      end
    end

    context 'when conversation_id is blank' do
      let(:conversation_id) { nil }

      it 'skips redis storage and still pushes to RTS' do
        expect(Freddy::GenerativeAi::PrefilledIncidentSummaryHandler).not_to receive(:new)
        expect(ServiceBot::Rts::PushToRts).to receive_message_chain(:new, :call)

        subject.call
      end
    end

    context 'when ticket_summary has blank subject and description' do
      let(:ticket_summary) { { subject: '', description: '' } }

      it 'stores empty strings for subject and conversation_summary' do
        expect(Freddy::GenerativeAi::PrefilledIncidentSummaryHandler).to receive(:new).with(
          params: {
            context: { conversation_id: conversation_id },
            messages: {
              subject: '',
              conversation_summary: ''
            }
          }
        ).and_return(summary_handler)

        subject.call
      end
    end
  end
end
