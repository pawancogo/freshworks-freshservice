# frozen_string_literal: true

require 'spec_helper'

# Covers the +NoSolutionArticles+ DM branch (KB search returned 0 articles).
# Mirrors NoServiceItems but uses +feedback_property: 'solutions'+ -- those
# two surfaces feed different feedback DB rollups, so the template_params shape
# must match the surface name product/Freddy expect.
RSpec.describe ServiceBot::FreddyCallbackHandlers::Gchat::Unknown::Dm::NoSolutionArticles, type: :controller do
  include Catalog::ItemHelper

  before_all do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current
  end

  def gchat_dm_params(options = {})
    {
      query_text: 'test query',
      message_id: '24851e3d-c6a0-443d-a0c6-5a8939d4befa',
      conversation_id: 'a14cda08-37e5-488b-8617-ff890519a727',
      channel_context: {
        user_email: @agent.email,
        account_id: Account.current.id,
        group_id: '1000001738',
        channel_unique_id: 'gchat-1234',
        event_type: 'message_received',
        channel_type: 'GCHAT',
        channel_id: 7_839_866_231_326_600_499,
        channel_thread_id: nil,
        channel_message_id: 'msg-123',
        markdown_text: nil
      },
      responses: [
        {
          intent_type: options[:intent_type] || 'unknown',
          nlu_intent: options[:nlu_intent] || 'solution_articles',
          intent_meta: { status: nil }
        }
      ]
    }.with_indifferent_access
  end

  describe '#initialize' do
    it 'stores params' do
      expect(described_class.new(params: gchat_dm_params).instance_variable_get(:@params)).not_to be_nil
    end
  end

  describe '#call' do
    it 'invokes ConvSummary then POSTs the cant_find_anything card' do
      # +expect_any_instance_of+ doesn't support +.ordered+; stub +.new+ to
      # return a concrete instance_double and assert order against it.
      conv = instance_double(ServiceBot::Freddy::ConvSummary, call: true)
      post = instance_double(ServiceBot::Actions::PostMessage)
      allow(ServiceBot::Freddy::ConvSummary).to receive(:new).with(params: gchat_dm_params).and_return(conv)
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(post)

      expect(conv).to receive(:call).ordered
      expect(post).to receive(:call).ordered

      described_class.new(params: gchat_dm_params).call
    end
  end

  describe '#message (private)' do
    it 'returns the raise_a_ticket message' do
      handler = described_class.new(params: gchat_dm_params)
      expect(handler.send(:message)).to eq(I18n.t('answer_bot.templates.raise_a_ticket_message'))
    end
  end

  describe '#cant_find_anything_payload (private)' do
    it 'invokes template_common_values with feedback_property solutions (call-shape regression)' do
      # The Gchat common-values hash drops +feedback_property+ from the returned
      # shape, so we lock in the *call*, not the resulting payload key.
      handler = described_class.new(params: gchat_dm_params)
      allow(ServiceBot::Freddy::ConvSummary).to receive(:new).and_return(instance_double(ServiceBot::Freddy::ConvSummary, call: true))
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_return(instance_double(ServiceBot::Actions::MessagePayloadFactory, dm_payload: {}))
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(instance_double(ServiceBot::Actions::PostMessage, call: true))

      expect(handler).to receive(:template_common_values).with('DM', feedback_property: 'solutions').and_return({})
      handler.call
    end

    it 'builds dm_payload via MessagePayloadFactory with cant_find_anything_template_gchat and the raise_a_ticket message' do
      dm_payload = { body: { 'GCHAT' => {} }, realm: 'gchat' }
      allow(ServiceBot::Freddy::ConvSummary).to receive(:new).and_return(instance_double(ServiceBot::Freddy::ConvSummary, call: true))
      expect(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).with(
        context: gchat_dm_params[:channel_context],
        template: :cant_find_anything_template_gchat,
        template_params: hash_including(message: I18n.t('answer_bot.templates.raise_a_ticket_message'))
      ).and_return(instance_double(ServiceBot::Actions::MessagePayloadFactory, dm_payload: dm_payload))
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(instance_double(ServiceBot::Actions::PostMessage, call: true))

      described_class.new(params: gchat_dm_params).call
    end
  end
end
