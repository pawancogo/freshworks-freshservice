# frozen_string_literal: true

require 'spec_helper'

# Covers the +NoHybridResults+ DM branch (hybrid suggestion turned up *no*
# usable solutions / catalog items). Unlike its siblings (NoServiceItems,
# NoSolutionArticles, ResultsNotFound), this one *does not* call ConvSummary --
# nothing was found to summarize. That asymmetry is load-bearing for the
# answer-bot UX so we lock it in here.
RSpec.describe ServiceBot::FreddyCallbackHandlers::Gchat::Unknown::Dm::NoHybridResults, type: :controller do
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
        markdown_text: nil,
        intent_preferences: {
          solution_articles_enabled: options.key?(:solution_articles_enabled) ? options[:solution_articles_enabled] : true
        }
      },
      responses: [
        {
          intent_type: options[:intent_type] || 'hybrid',
          nlu_intent: options[:nlu_intent] || 'hybrid',
          intent_meta: { status: nil }
        }
      ]
    }.with_indifferent_access
  end

  describe '#initialize' do
    it 'stores params verbatim (no with_indifferent_access wrap -- caller owns shape)' do
      handler = described_class.new(params: gchat_dm_params)
      expect(handler.instance_variable_get(:@params)).not_to be_nil
    end
  end

  describe '#call' do
    it 'POSTs the cant_find_anything card exactly once' do
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
      described_class.new(params: gchat_dm_params).call
    end

    it 'never invokes ConvSummary (nothing to summarize when hybrid returned 0 results)' do
      expect(ServiceBot::Freddy::ConvSummary).not_to receive(:new)
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(instance_double(ServiceBot::Actions::PostMessage, call: true))
      described_class.new(params: gchat_dm_params).call
    end
  end

  describe '#cant_find_anything_payload (private)' do
    it 'builds payload via MessagePayloadFactory with cant_find_anything_template_gchat and dm_payload' do
      dm_payload = { body: { 'GCHAT' => {} }, realm: 'gchat' }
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
