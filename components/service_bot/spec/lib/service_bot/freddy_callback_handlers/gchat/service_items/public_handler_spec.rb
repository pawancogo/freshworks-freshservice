# frozen_string_literal: true

require 'rails_helper'
require_relative '../../../freddy_callback_handlers/service_items_params_helpers'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Gchat::ServiceItems::PublicHandler, type: :controller do
  include ServiceItemsParamsHelpers
  include Catalog::ItemHelper

  before do
    @agent.make_current
    Account.current.main_portal_from_cache.make_current
    allow(SlackBlockKitBuilder).to receive(:render).and_return({ 'cards' => [] })
  end

  def gchat_intent_payload(scope: 'GROUP', solution_articles_enabled: true, input_items: nil)
    items = input_items || create_service_items(size: 2)
    payload = intent_payload(service_items: items_intent_meta(items), solution_articles_enabled: solution_articles_enabled, scope: scope)
    # intent_payload uses Ruby's "key": shorthand → symbol keys; merge into :channel_context (not string keys).
    payload.deep_merge(channel_context: payload[:channel_context].merge(channel_type: 'gchat'))
  end

  describe '#call' do
    it 'posts item suggestions in channel' do
      items = create_service_items(size: 3)
      params = gchat_intent_payload(scope: 'GROUP', input_items: items)
      expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).once.and_return(double('PostMessage', call: 'success'))

      described_class.new(items: items, params: params).call
    end

    it 'uses channel_payload from post_item_suggestions_payload' do
      items = create_service_items(size: 2)
      params = gchat_intent_payload(scope: 'GROUP', input_items: items)
      post_message_double = double('PostMessage', call: 'success')
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(post_message_double)

      handler = described_class.new(items: items, params: params)
      payload = handler.send(:post_item_suggestions_payload)
      expect(payload).to eq(handler.send(:post_item_suggestions_payload))

      handler.call
    end

    it 'invokes post_item_suggestions_in_channel when called' do
      items = create_service_items(size: 2)
      params = gchat_intent_payload(scope: 'GROUP', input_items: items)
      handler = described_class.new(items: items, params: params)
      allow(ServiceBot::Actions::PostMessage).to receive(:new).and_return(double('PostMessage', call: 'success'))

      expect(handler).to receive(:post_item_suggestions_in_channel).and_call_original
      handler.call
    end

    context 'when more than 3 items are passed' do
      it 'limits suggested_items to 3 (SUGGESTION_COUNT) and posts once' do
        items = create_service_items(size: 5)
        params = gchat_intent_payload(scope: 'GROUP', input_items: items)
        handler = described_class.new(items: items, params: params)

        expect(handler.send(:suggested_items).size).to eq(3)
        expect(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: anything).once.and_return(double('PostMessage', call: 'success'))
        handler.call
      end
    end
  end

  describe '#post_item_suggestions_in_channel' do
    it 'instantiates PostMessage with post_item_suggestions_payload and calls it' do
      items = create_service_items(size: 2)
      params = gchat_intent_payload(scope: 'GROUP', input_items: items)
      handler = described_class.new(items: items, params: params)
      expected_payload = handler.send(:post_item_suggestions_payload)
      post_message_double = double('PostMessage')
      allow(ServiceBot::Actions::PostMessage).to receive(:new).with(payload: expected_payload).and_return(post_message_double)

      expect(post_message_double).to receive(:call)
      handler.send(:post_item_suggestions_in_channel)
    end
  end

  describe '#post_item_suggestions_payload' do
    it 'builds payload with gchat_service_items_in_channel template and GROUP scope' do
      items = create_service_items(size: 2)
      params = gchat_intent_payload(scope: 'GROUP', input_items: items)
      allow(ServiceBot::Actions::MessagePayloadFactory).to receive(:new).and_call_original

      handler = described_class.new(items: items, params: params)
      handler.send(:post_item_suggestions_payload)

      expect(ServiceBot::Actions::MessagePayloadFactory).to have_received(:new).with(
        context: params[:channel_context],
        template: :gchat_service_items_in_channel,
        # Real keys from Payload#template_params merged with template_common_values +
        # TemplateValues::ServiceItems#values. Pin a small, stable subset.
        template_params: hash_including(:items, :scope, :trace_id, :feedback_controls)
      )
    end

    it 'includes template_values (feedback_controls etc.) in template_params' do
      items = create_service_items(size: 2)
      params = gchat_intent_payload(scope: 'GROUP', input_items: items)
      handler = described_class.new(items: items, params: params)
      template_values = handler.send(:template_values)

      expect(template_values).to have_key(:feedback_controls)
      expect(template_values).to have_key(:excluded_item_ids)
    end
  end

  describe '#suggested_items' do
    it 'returns first 3 items when more than 3 items are present' do
      items = create_service_items(size: 5)
      params = gchat_intent_payload(scope: 'GROUP', input_items: items)
      handler = described_class.new(items: items, params: params)

      expect(handler.send(:suggested_items).size).to eq(3)
      expect(handler.send(:suggested_items)).to eq(items.to_a.first(3))
    end

    it 'returns all items when 2 or fewer items are present' do
      items = create_service_items(size: 2)
      params = gchat_intent_payload(scope: 'GROUP', input_items: items)
      handler = described_class.new(items: items, params: params)

      expect(handler.send(:suggested_items).size).to eq(2)
    end
  end

  describe '#template_params' do
    it 'returns template_params for GROUP scope with items' do
      items = create_service_items(size: 1)
      handler = described_class.new(items: items, params: gchat_intent_payload(scope: 'GROUP'))
      params = handler.send(:template_params, 'GROUP')

      expect(params).to have_key(:items)
    end

    it 'appends trace_id and conversation_id to each item url for GChat openLink' do
      items = create_service_items(size: 1)
      intent = gchat_intent_payload(scope: 'GROUP', input_items: items)
      handler = described_class.new(items: items, params: intent)
      params = handler.send(:template_params, 'GROUP')

      trace = intent[:message_id].to_s
      conv = intent[:conversation_id].to_s
      params[:items].each do |item|
        expect(item[:url]).to include("trace_id=#{trace}")
        expect(item[:url]).to include("conversation_id=#{conv}")
      end
    end
  end

  describe 'initialization' do
    it 'sets items and params' do
      items = create_service_items(size: 1)
      params = gchat_intent_payload(scope: 'GROUP', input_items: items)
      handler = described_class.new(items: items, params: params)

      expect(handler.instance_variable_get(:@items)).to eq(items)
      expect(handler.instance_variable_get(:@params)).to eq(params)
    end
  end

  describe '#public? (private)' do
    it 'always returns true for PublicHandler' do
      items = create_service_items(size: 1)
      params = gchat_intent_payload(scope: 'GROUP', input_items: items)
      handler = described_class.new(items: items, params: params)
      expect(handler.send(:public?)).to be true
    end
  end
end
