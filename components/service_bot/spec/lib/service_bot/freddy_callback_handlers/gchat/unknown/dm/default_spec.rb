# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Gchat::Unknown::Dm::Default, type: :controller do
  include Catalog::ItemHelper

  before_all do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current
  end

  before { @agent.make_current }

  def params(options = {})
    {
      query_text: options[:query_text] || 'I have an issue',
      message_id: '24851e3d-c6a0-443d-a0c6-5a8939d4befa',
      conversation_id: 'a14cda08-37e5-488b-8617-ff890519a727',
      message: options[:message],
      hide_feedback_buttons: options[:hide_feedback_buttons],
      channel_context: {
        user_email: @agent.email,
        account_id: Account.current.id,
        channel_unique_id: 'gchat-1234',
        event_type: 'message_received',
        channel_type: 'GCHAT',
        channel_message_id: 'msg-123',
        scope: 'DM'
      },
      responses: [
        {
          intent_type: 'unknown',
          nlu_intent: 'unknown',
          intent_meta: {
            status: options[:status]
          },
          message_text: options[:message_text] || 'Follow up message'
        }
      ]
    }.with_indifferent_access
  end

  before do
    allow(WorkspaceStrategies::Helpers::User).to receive(:fetch).and_return(
      double('portal_helper', host: 'sample.freshservice.com')
    )
    allow(Rails.application.routes.url_helpers).to receive(:support_tickets_new_url).and_return(
      'https://sample.freshservice.com/support/tickets/new'
    )
    allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double('PostMessage', call: 'success'))
    allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(
      double('PayloadFactory', dm_payload: { realm: 'gchat', user_email: 'agent@example.com' })
    )
    allow(ServiceBot::Freddy::ConvSummary).to receive(:new).and_return(double('ConvSummary', call: nil))
  end

  describe '#initialize' do
    it 'stores params' do
      handler = described_class.new(params: params)
      expect(handler.instance_variable_get(:@params)).not_to be_nil
    end
  end

  describe '#call' do
    it 'posts default unknown card' do
      expect(ServiceBot::Actions::PostMessage).to receive(:new).once.and_return(double(call: 'ok'))
      described_class.new(params: params).call
    end

    context 'when responsible_ai_policy_violation? is true' do
      it 'posts policy violation message and returns early' do
        allow_any_instance_of(described_class).to receive(:responsible_ai_policy_violation?).and_return(true)
        allow_any_instance_of(described_class).to receive(:policy_violation_message).and_return('Policy violation')
        described_class.new(params: params).call
        expect(ServiceBot::Actions::PostMessage).to have_received(:new).once
      end
    end

    context 'when raise_a_ticket_message? is true' do
      it 'calls conv_summary_from_freddy' do
        allow_any_instance_of(described_class).to receive(:raise_a_ticket_message?).and_return(true)
        expect(ServiceBot::Freddy::ConvSummary).to receive(:new).and_return(double(call: nil))
        described_class.new(params: params).call
      end
    end

    context 'when raise_a_ticket_message? is false' do
      it 'does not call conv_summary_from_freddy' do
        allow_any_instance_of(described_class).to receive(:raise_a_ticket_message?).and_return(false)
        expect(ServiceBot::Freddy::ConvSummary).not_to receive(:new)
        described_class.new(params: params).call
      end
    end
  end

  describe '#default_unknown_card_payload (private)' do
    it 'excludes raise_ticket_portal_url when hide_feedback_buttons? is true' do
      p = params(hide_feedback_buttons: true)
      handler = described_class.new(params: p)
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new) do |args|
        expect(args[:template_params]).not_to have_key(:raise_ticket_portal_url)
        double('PayloadFactory', dm_payload: { realm: 'gchat' })
      end
      handler.send(:default_unknown_card_payload)
    end

    context 'when follow_up_required? is true' do
      it 'returns responses.first[:message_text]' do
        handler = described_class.new(params: params(status: 'FOLLOWUP_FOR_INTENT_DETECTION', message_text: 'Follow up text'))
        allow(handler).to receive(:follow_up_required?).and_return(true)
        allow(handler).to receive(:attachment_found?).and_return(false)
        expect(handler.send(:message)).to eq('Follow up text')
      end
    end

    context 'when attachment_found? is true' do
      it 'still returns raise_a_ticket_message (gchat default message has no attachment branch)' do
        handler = described_class.new(params: params(status: 'ATTACHMENT_NOT_SUPPORTED'))
        allow(handler).to receive(:follow_up_required?).and_return(false)
        allow(handler).to receive(:attachment_found?).and_return(true)
        expect(handler.send(:message)).to eq(I18n.t('answer_bot.templates.raise_a_ticket_message'))
      end
    end

    context 'when attachment_processing_issue? is true' do
      it 'still returns raise_a_ticket_message (gchat default message has no attachment-processing branch)' do
        allow(Account.current).to receive(:mee_multi_modal_support?).and_return(true)
        handler = described_class.new(params: params(status: 'ATTACHMENT_SIZE_EXCEEDED'))
        allow(handler).to receive(:follow_up_required?).and_return(false)
        allow(handler).to receive(:attachment_found?).and_return(false)
        expect(handler.send(:message)).to eq(I18n.t('answer_bot.templates.raise_a_ticket_message'))
      end
    end

    context 'when va_summarize_enabled? is true' do
      it 'returns raise_a_ticket_message (handler does not branch on va_summarize for message)' do
        allow(Account.current).to receive(:va_summarize_enabled?).and_return(true)
        allow(Account.current).to receive(:mee_agent_live_handover?).and_return(true)
        handler = described_class.new(params: params)
        allow(handler).to receive(:follow_up_required?).and_return(false)
        allow(handler).to receive(:attachment_found?).and_return(false)
        allow(handler).to receive(:attachment_processing_issue?).and_return(false)
        expect(handler.send(:message)).to eq(I18n.t('answer_bot.templates.raise_a_ticket_message'))
      end

      it 'returns raise_a_ticket_message when mee_agent_live_handover? is false' do
        allow(Account.current).to receive(:va_summarize_enabled?).and_return(true)
        allow(Account.current).to receive(:mee_agent_live_handover?).and_return(false)
        handler = described_class.new(params: params)
        allow(handler).to receive(:follow_up_required?).and_return(false)
        allow(handler).to receive(:attachment_found?).and_return(false)
        allow(handler).to receive(:attachment_processing_issue?).and_return(false)
        expect(handler.send(:message)).to eq(I18n.t('answer_bot.templates.raise_a_ticket_message'))
      end
    end

    context 'when va_summarize_enabled? is false and no other conditions match' do
      it 'returns raise_a_ticket_message' do
        allow(Account.current).to receive(:va_summarize_enabled?).and_return(false)
        handler = described_class.new(params: params)
        allow(handler).to receive(:follow_up_required?).and_return(false)
        allow(handler).to receive(:attachment_found?).and_return(false)
        allow(handler).to receive(:attachment_processing_issue?).and_return(false)
        expect(handler.send(:message)).to eq(I18n.t('answer_bot.templates.raise_a_ticket_message'))
      end
    end
  end

  describe '#hide_feedback_buttons? (private)' do
    it 'returns true when follow_up_required?' do
      handler = described_class.new(params: params(status: 'FOLLOWUP_FOR_INTENT_DETECTION'))
      expect(handler.send(:hide_feedback_buttons?)).to be true
    end

    it 'returns true when hide_feedback_buttons param is set' do
      handler = described_class.new(params: params(hide_feedback_buttons: true))
      expect(handler.send(:hide_feedback_buttons?)).to be true
    end

    it 'returns false otherwise' do
      handler = described_class.new(params: params)
      expect(handler.send(:hide_feedback_buttons?)).to be false
    end
  end

  describe '#message (private)' do
    it 'returns @params[:message] when present' do
      handler = described_class.new(params: params(message: 'Custom'))
      expect(handler.send(:message)).to eq('Custom')
    end

    it 'returns message_text when follow_up_required?' do
      handler = described_class.new(params: params(status: 'FOLLOWUP_FOR_INTENT_DETECTION', message_text: 'Please follow up'))
      expect(handler.send(:message)).to eq('Please follow up')
    end

    it 'returns default raise_a_ticket message otherwise' do
      handler = described_class.new(params: params)
      expect(handler.send(:message)).to eq(I18n.t('answer_bot.templates.raise_a_ticket_message'))
    end
  end

  describe '#raise_a_ticket_message? (private)' do
    it 'returns true when message equals raise_a_ticket i18n text' do
      handler = described_class.new(params: params)
      allow(handler).to receive(:message).and_return(I18n.t('answer_bot.templates.raise_a_ticket_message'))
      expect(handler.send(:raise_a_ticket_message?)).to be true
    end

    it 'returns false for other messages' do
      handler = described_class.new(params: params(message: 'Some other message'))
      expect(handler.send(:raise_a_ticket_message?)).to be false
    end
  end

  describe '#follow_up_required? (private)' do
    it 'returns true when status is FOLLOWUP_FOR_INTENT_DETECTION' do
      handler = described_class.new(params: params(status: 'FOLLOWUP_FOR_INTENT_DETECTION'))
      expect(handler.send(:follow_up_required?)).to be true
    end

    it 'returns false for other statuses' do
      handler = described_class.new(params: params(status: 'unknown'))
      expect(handler.send(:follow_up_required?)).to be false
    end
  end

  describe '#default_unknown_card_payload' do
    it 'builds payload via MessagePayloadFactory with cant_find_anything_template_gchat' do
      allow(Account.current).to receive(:va_summarize_enabled?).and_return(false)
      dm_payload = { body: { 'GCHAT' => {} }, realm: 'gchat' }
      test_params = params
      expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
        context: test_params[:channel_context],
        template: :cant_find_anything_template_gchat,
        template_params: hash_including(
          scope: 'DM',
          message: I18n.t('answer_bot.templates.raise_a_ticket_message'),
          follow_up_required: false
        )
      ).and_return(instance_double(ServiceBot::Actions::MessagePayloadFactory, dm_payload: dm_payload))

      handler = described_class.new(params: test_params)
      allow(handler).to receive(:follow_up_required?).and_return(false)
      allow(handler).to receive(:attachment_found?).and_return(false)
      allow(handler).to receive(:attachment_processing_issue?).and_return(false)

      expect(handler.send(:default_unknown_card_payload)).to eq(dm_payload)
    end
  end

  describe '#post_policy_violation_message' do
    it 'builds policy_violation_payload with channel_context and calls PostMessage' do
      test_params = params(status: 'RESPONSIBLE_AI_POLICY_VIOLATION')
      dm_payload = { body: { 'GCHAT' => {} }, realm: 'gchat' }
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
        context: test_params[:channel_context],
        template: :gchat_simple_message,
        template_params: { message: I18n.t('answer_bot.templates.policy_violation') }
      ).and_return(instance_double(ServiceBot::Actions::MessagePayloadFactory, dm_payload: dm_payload))
      post_message = instance_double(ServiceBot::Actions::PostMessage, call: true)
      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: dm_payload).and_return(post_message)

      handler = described_class.new(params: test_params)
      handler.send(:post_policy_violation_message)
    end
  end
end
