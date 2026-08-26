# frozen_string_literal: true

require 'spec_helper'

# Covers the +NoServiceItems+ DM branch (catalog/service-item search returned 0).
# Locks in two non-obvious behaviors:
#   1. ConvSummary IS invoked even though no items were found -- product wants
#      the user's free-text intent captured for the raise-ticket flow.
#   2. The handler funnels through its private +#template_params+ wrapper that
#      passes +feedback_property: 'catalog_items'+ to +template_common_values+.
#      The Gchat common-values hash does *not* echo +feedback_property+ in the
#      returned shape today (vs. Slack which threads it into +search_on_portal_url+),
#      so the regression here is on the *call shape*, not the resulting payload.
RSpec.describe ServiceBot::FreddyCallbackHandlers::Gchat::Unknown::Dm::NoServiceItems, type: :controller do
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
          nlu_intent: options[:nlu_intent] || 'service_items',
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
    it 'invokes ConvSummary then POSTs the cant_find_anything card (in that order)' do
      # +expect_any_instance_of+ doesn't support +.ordered+, so stub
      # +PostMessage.new+ to return a concrete instance_double and assert order
      # against that instance.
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

  describe '#template_params (private)' do
    it 'invokes template_common_values with the catalog_items surface flag' do
      handler = described_class.new(params: gchat_dm_params)
      # Lock in the *call shape* -- this is the only thing that distinguishes
      # NoServiceItems from NoSolutionArticles on the Gchat side today.
      expect(handler).to receive(:template_common_values).with('DM', feedback_property: 'catalog_items').and_return({})
      handler.send(:template_params)
    end

    it 'merges the raise_a_ticket message into the result' do
      handler = described_class.new(params: gchat_dm_params)
      allow(handler).to receive(:template_common_values).and_return({})
      expect(handler.send(:template_params)[:message]).to eq(I18n.t('answer_bot.templates.raise_a_ticket_message'))
    end
  end

  describe '#cant_find_anything_payload (private)' do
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
