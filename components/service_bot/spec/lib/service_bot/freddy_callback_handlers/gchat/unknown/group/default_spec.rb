# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Gchat::Unknown::Group::Default, type: :controller do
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
        group_id: '1000001738',
        channel_unique_id: 'gchat-1234',
        event_type: 'message_received',
        channel_type: 'GCHAT',
        channel_message_id: 'msg-123',
        scope: 'GROUP'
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
    allow(ServiceBot::Gchat::RaiseTicketPortalUrl).to receive(:build).and_return('https://example.com/raise')
    allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double('PostMessage', call: 'success'))
    allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(
      double('PayloadFactory', channel_payload: { realm: 'gchat', group_id: '1000001738' })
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
    it 'posts cant find anything message in channel' do
      expect(ServiceBot::Actions::PostMessage).to receive(:new).once.and_return(double(call: 'ok'))
      described_class.new(params: params).call
    end

    context 'when responsible_ai_policy_violation? is true' do
      it 'posts policy violation message and skips cant_find_anything' do
        allow_any_instance_of(described_class).to receive(:responsible_ai_policy_violation?).and_return(true)
        allow_any_instance_of(described_class).to receive(:policy_violation_payload).and_return(
          double('PolicyViolationPayload', channel_payload: { realm: 'gchat' })
        )
        expect(described_class).not_to receive(:post_cant_find_anything_in_channel)
        described_class.new(params: params).call
      end
    end

    context 'when message is raise a ticket message' do
      it 'calls conv_summary_from_freddy' do
        allow_any_instance_of(described_class).to receive(:raise_a_ticket_message?).and_return(true)
        expect(ServiceBot::Freddy::ConvSummary).to receive(:new).and_return(double(call: nil))
        described_class.new(params: params).call
      end
    end

    context 'when message is not raise a ticket message' do
      it 'does not call conv_summary_from_freddy' do
        allow_any_instance_of(described_class).to receive(:raise_a_ticket_message?).and_return(false)
        expect(ServiceBot::Freddy::ConvSummary).not_to receive(:new)
        described_class.new(params: params).call
      end
    end
  end

  describe '#values (private)' do
    it 'returns base template values merged with cant_find_anything_message' do
      handler = described_class.new(params: params)
      result = handler.send(:values)
      expect(result).to have_key(:trace_id)
      expect(result).to have_key(:message)
    end

    it 'excludes raise_ticket_portal_url when hide_feedback_buttons? is true' do
      p = params(hide_feedback_buttons: true)
      handler = described_class.new(params: p)
      result = handler.send(:values)
      expect(result).not_to have_key(:raise_ticket_portal_url)
    end

    it 'includes raise_ticket_portal_url when hide_feedback_buttons? is false' do
      handler = described_class.new(params: params)
      result = handler.send(:values)
      expect(result).to have_key(:raise_ticket_portal_url)
    end
  end

  describe '#cant_find_anything_message (private)' do
    it 'returns @params[:message] when present' do
      handler = described_class.new(params: params(message: 'Custom message'))
      expect(handler.send(:cant_find_anything_message)).to eq('Custom message')
    end

    it 'returns message_text when follow_up_required?' do
      handler = described_class.new(params: params(status: 'FOLLOWUP_FOR_INTENT_DETECTION', message_text: 'Follow up'))
      expect(handler.send(:cant_find_anything_message)).to eq('Follow up')
    end

    it 'returns default raise_a_ticket message when no special conditions' do
      handler = described_class.new(params: params)
      expect(handler.send(:cant_find_anything_message)).to include(I18n.t('answer_bot.templates.raise_a_ticket_message'))
    end
  end

  describe '#status (private)' do
    it 'extracts status from responses intent_meta' do
      p = params(status: 'FOLLOWUP_FOR_INTENT_DETECTION')
      handler = described_class.new(params: p)
      expect(handler.send(:status)).to eq('FOLLOWUP_FOR_INTENT_DETECTION')
    end

    it 'returns nil when status is not set' do
      handler = described_class.new(params: params)
      expect(handler.send(:status)).to be_nil
    end
  end

  describe '#follow_up_required? (private)' do
    it 'returns true when status is FOLLOWUP_FOR_INTENT_DETECTION' do
      handler = described_class.new(params: params(status: 'FOLLOWUP_FOR_INTENT_DETECTION'))
      expect(handler.send(:follow_up_required?)).to be true
    end

    it 'returns false for other statuses' do
      handler = described_class.new(params: params(status: 'NORMAL'))
      expect(handler.send(:follow_up_required?)).to be false
    end
  end

  describe '#raise_a_ticket_message? (private)' do
    it 'returns true when message matches raise_a_ticket i18n key' do
      handler = described_class.new(params: params)
      allow(handler).to receive(:cant_find_anything_message).and_return(I18n.t('answer_bot.templates.raise_a_ticket_message'))
      expect(handler.send(:raise_a_ticket_message?)).to be true
    end

    it 'returns true when message matches let_human_help i18n key' do
      handler = described_class.new(params: params)
      allow(handler).to receive(:cant_find_anything_message).and_return(I18n.t('answer_bot.templates.let_human_help'))
      expect(handler.send(:raise_a_ticket_message?)).to be true
    end

    it 'returns false for other messages' do
      handler = described_class.new(params: params(message: 'Something else'))
      expect(handler.send(:raise_a_ticket_message?)).to be false
    end
  end

  describe '#hide_feedback_buttons? (private)' do
    it 'returns true when hide_feedback_buttons param is present' do
      handler = described_class.new(params: params(hide_feedback_buttons: true))
      expect(handler.send(:hide_feedback_buttons?)).to be true
    end

    it 'returns true when follow_up_required? is true' do
      handler = described_class.new(params: params(status: 'FOLLOWUP_FOR_INTENT_DETECTION'))
      expect(handler.send(:hide_feedback_buttons?)).to be true
    end

    it 'returns false when neither condition is true' do
      handler = described_class.new(params: params)
      expect(handler.send(:hide_feedback_buttons?)).to be false
    end
  end
end
