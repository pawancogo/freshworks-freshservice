# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Gchat::Common, type: :unit do
  before_all do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current
  end

  let(:host_class) do
    Class.new do
      include ServiceBot::FreddyCallbackHandlers::Gchat::Common

      def initialize(params:)
        @params = params
      end
    end
  end

  def base_params(overrides = {})
    {
      query_text: 'printer issues',
      message_id: 'trace-msg-abc',
      conversation_id: 'conv-uuid-123',
      channel_context: {
        group_id: '33000005005',
        event_type: :message_received,
        scope: 'DM',
        channel_unique_id: 'gchat-ws',
        channel_thread_id: 'spaces/AAAA/threads/t1',
        channel_message_id: 'spaces/AAAA/messages/m1',
        markdown_text: 'markdown text here'
      },
      responses: [
        { intent_meta: { status: nil } }
      ]
    }.deep_merge(overrides).with_indifferent_access
  end

  subject(:host) { host_class.new(params: base_params) }

  before do
    allow(WorkspaceStrategies::Helpers::User).to receive(:fetch).and_return(
      double('portal_helper', host: 'sample.freshservice.com')
    )
    allow(Rails.application.routes.url_helpers).to receive(:support_tickets_new_url).and_return(
      'https://sample.freshservice.com/support/tickets/new'
    )
  end

  describe '#query_text' do
    it 'returns query_text truncated to 500 chars' do
      long_text = 'x' * 600
      h = host_class.new(params: base_params(query_text: long_text))
      expect(h.query_text.length).to eq(501)
    end

    it 'returns the full query_text when under 500 chars' do
      expect(host.query_text).to eq('printer issues')
    end
  end

  describe '#template_common_values' do
    it 'returns a hash with trace_id from message_id' do
      result = host.template_common_values('DM')
      expect(result[:trace_id]).to eq('trace-msg-abc')
    end

    it 'returns parent_thread_id from channel_thread_id' do
      result = host.template_common_values('DM')
      expect(result[:parent_thread_id]).to eq('spaces/AAAA/threads/t1')
    end

    it 'includes raise_ticket_portal_url' do
      result = host.template_common_values('DM')
      expect(result).to have_key(:raise_ticket_portal_url)
    end

    it 'includes feedback thumb up/down payloads' do
      result = host.template_common_values('DM')
      expect(result).to have_key(:gchat_feedback_thumbs_up_payload)
      expect(result).to have_key(:gchat_feedback_thumbs_down_payload)
    end
  end

  describe '#trace_id (private)' do
    it 'returns message_id from params' do
      expect(host.send(:trace_id)).to eq('trace-msg-abc')
    end
  end

  describe '#parent_thread_id (private)' do
    it 'returns channel_thread_id when present' do
      expect(host.send(:parent_thread_id)).to eq('spaces/AAAA/threads/t1')
    end

    it 'falls back to channel_message_id when channel_thread_id is absent' do
      h = host_class.new(params: base_params(channel_context: { channel_thread_id: nil }))
      expect(h.send(:parent_thread_id)).to eq('spaces/AAAA/messages/m1')
    end
  end

  describe '#parent_query_text (private)' do
    it 'returns nil when parent_query_text is not in params' do
      expect(host.send(:parent_query_text)).to be_nil
    end

    it 'returns truncated parent_query_text when present' do
      h = host_class.new(params: base_params(parent_query_text: 'parent query'))
      expect(h.send(:parent_query_text)).to eq('parent query')
    end

    it 'truncates parent_query_text to 500 chars' do
      h = host_class.new(params: base_params(parent_query_text: 'p' * 600))
      expect(h.send(:parent_query_text).length).to eq(501)
    end
  end

  describe '#chatgpt_enabled? (private)' do
    it 'delegates to Account.current.va_summarize_enabled?' do
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
      expect(host.send(:chatgpt_enabled?)).to be true
    end

    it 'returns false when va_summarize is disabled' do
      allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(false)
      expect(host.send(:chatgpt_enabled?)).to be false
    end
  end

  describe '#feedback_message (private)' do
    context 'when chatgpt is enabled (va_summarize)' do
      it 'returns a space character' do
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(true)
        expect(host.send(:feedback_message)).to eq(' ')
      end
    end

    context 'when chatgpt is disabled' do
      it 'returns the i18n try_below_options text' do
        allow_any_instance_of(Account).to receive(:va_summarize_enabled?).and_return(false)
        expect(host.send(:feedback_message)).to eq(I18n.t('answer_bot.templates.try_below_options'))
      end
    end
  end

  describe '#summary_response_status? (private)' do
    context 'when response status matches SUMMARIZATION_STATUS' do
      it 'returns true' do
        h = host_class.new(params: base_params(
          responses: [{ intent_meta: { status: ServiceBot::SUMMARIZATION_STATUS } }]
        ))
        expect(h.send(:summary_response_status?)).to be true
      end
    end

    context 'when response status does not match' do
      it 'returns false' do
        h = host_class.new(params: base_params(
          responses: [{ intent_meta: { status: 'OTHER_STATUS' } }]
        ))
        expect(h.send(:summary_response_status?)).to be false
      end
    end
  end

  describe '#markdown_text (private)' do
    it 'returns markdown_text from channel_context' do
      expect(host.send(:markdown_text)).to eq('markdown text here')
    end
  end

  describe '#conv_summary_from_freddy (private)' do
    it 'delegates to Freddy::ConvSummary with current params' do
      summary = instance_double(ServiceBot::Freddy::ConvSummary, call: 'summary text')
      expect(ServiceBot::Freddy::ConvSummary).to receive(:new).with(params: base_params).and_return(summary)
      expect(host.send(:conv_summary_from_freddy)).to eq('summary text')
    end
  end

  describe 'feedback thumb payloads' do
    it 'uses parent_query_text in thumb payload query_text when present' do
      h = host_class.new(params: base_params(parent_query_text: 'parent question text'))
      result = h.template_common_values('DM')
      expect(result[:gchat_feedback_thumbs_up_payload][:query_text]).to eq('parent question text')
      expect(result[:gchat_feedback_thumbs_down_payload][:query_text]).to eq('parent question text')
    end
  end
end
